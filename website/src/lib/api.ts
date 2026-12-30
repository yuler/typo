// Fetch wrapper for the core JSON API (same origin, `/api/v1`). See CORE.md "Website API".

export interface Account {
  id: string
  name: string
  slug: string
  personal: boolean
  active: boolean
}

export interface IdentityAccount extends Account {
  user: { id: string, name: string, role: string, avatar_url: string }
}

export interface Identity {
  id: string
  email: string
  staff: boolean
  name: string
  accounts: IdentityAccount[]
}

export interface Session {
  id: string
  kind: string
  user_agent: string | null
  user_agent_summary: string
  desktop_version: string | null
  ip_address: string | null
  created_at: string
  last_active_at: string | null
  current: boolean
}

export interface UsageSummary {
  cost_usd: number
  cost_cny: number
  input_tokens: number
  output_tokens: number
  cached_tokens: number
  total_tokens: number
}

export interface AccountStats {
  completions: number
  slash_prompts: number
  flashcards: number
  ai: { currency: string, exchange_rate: number, total: UsageSummary, platform: UsageSummary, byok: UsageSummary }
}

export interface PlatformDailyUsage {
  date: string
  completions: number
  input_tokens: number
  output_tokens: number
  cached_tokens: number
  total_tokens: number
  cost_cny: number
}

export interface AdminStats {
  accounts_count: number
  completions_count: number
  currency: string
  platform: UsageSummary
  platform_today: UsageSummary
  platform_daily: PlatformDailyUsage[]
  personal_accounts: { name: string, slug: string, total_completions: number, today_completions: number, cost_cny: number }[]
}

export type DeviceAuthorizationStatus = 'pending' | 'approved' | 'consumed' | 'denied' | 'expired'

export interface DeviceAuthorization {
  user_code: string
  status: DeviceAuthorizationStatus
  expires_at: string
}

export class ApiError extends Error {
  constructor(public status: number, public body: any) {
    super(typeof body?.error === 'string' ? body.error : `Request failed (${status})`)
  }
}

let onUnauthorized = () => {
  const returnTo = `${window.location.pathname}${window.location.search}`
  window.location.assign(`/login?return_to=${encodeURIComponent(returnTo)}`)
}

/** Lets the app navigate client-side instead of a full page load on 401. */
export function setUnauthorizedHandler(handler: () => void) {
  onUnauthorized = handler
}

interface RequestOptions {
  method?: 'GET' | 'POST' | 'PATCH' | 'DELETE'
  body?: unknown
  /** Skip the 401 -> /login redirect (e.g. probing whether the user is signed in). */
  allowUnauthorized?: boolean
}

export async function request<T>(path: string, { method = 'GET', body, allowUnauthorized }: RequestOptions = {}): Promise<{ data: T, response: Response }> {
  const response = await fetch(`/api/v1${path}`, {
    method,
    credentials: 'same-origin',
    headers: {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-Requested-With': 'XMLHttpRequest',
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  })

  const text = await response.text()
  let data: any = null
  try {
    data = text ? JSON.parse(text) : null
  }
  catch {
    data = null
  }

  if (!response.ok) {
    if (response.status === 401 && !allowUnauthorized)
      onUnauthorized()
    throw new ApiError(response.status, data)
  }
  return { data: data as T, response }
}

async function json<T>(path: string, options?: RequestOptions): Promise<T> {
  return (await request<T>(path, options)).data
}

const seg = encodeURIComponent

function createApi(defaults: Pick<RequestOptions, 'allowUnauthorized'> = {}) {
  const call = <T>(path: string, options: RequestOptions = {}) => json<T>(path, { ...defaults, ...options })

  return {
    /** Emails a sign-in code. In development the code comes back in `X-Magic-Link-Code`. */
    async requestCode(email: string) {
      const { data, response } = await request<{ email: string }>('/session', { method: 'POST', body: { email }, allowUnauthorized: true })
      return { email: data.email, devCode: response.headers.get('X-Magic-Link-Code') }
    },
    verifyCode: (code: string) => call<Identity>('/session/magic_link', { method: 'POST', body: { code }, allowUnauthorized: true }),
    signOut: () => call<null>('/session', { method: 'DELETE', allowUnauthorized: true }),
    identity: () => call<Identity>('/identity'),
    onboard: (signup: { username: string, nickname: string }) => call<Account>('/onboarding', { method: 'POST', body: { signup } }),
    sessions: () => call<Session[]>('/my/sessions'),
    revokeSession: (id: string) => call<null>(`/my/sessions/${seg(id)}`, { method: 'DELETE' }),
    deviceAuthorization: (code: string) => call<DeviceAuthorization>(`/device/authorization/${seg(code)}`),
    decideDeviceAuthorization: (code: string, decision: 'approve' | 'deny') =>
      call<DeviceAuthorization>(`/device/authorization/${seg(code)}`, { method: 'PATCH', body: { decision } }),
    accountStats: (slug: string) => call<AccountStats>(`/accounts/${seg(slug)}/stats`),
    adminStats: () => call<AdminStats>('/admin/stats'),
  }
}

export type Api = ReturnType<typeof createApi>

/** Redirects to /login on 401 (for event handlers). */
export const api = createApi()

/** Throws on 401 without redirecting; loaders/actions turn that into a redirect themselves. */
export const quietApi = createApi({ allowUnauthorized: true })
