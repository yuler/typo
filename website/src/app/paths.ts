import type { Identity } from '@/lib/api'

/** Top-level account app paths. Each must be in core's RESERVED_SLUGS (see reserved-slugs.test.ts). */
export const APP_PATHS = {
  login: '/login',
  device: '/device',
  onboarding: '/onboarding',
  admin: '/admin',
} as const

/** Only same-site relative paths are allowed as `return_to` (no open redirects, no loop back to /login). */
export function safeReturnTo(value: string | null | undefined): string | null {
  if (!value || !value.startsWith('/') || value.startsWith('//') || value.startsWith('/\\'))
    return null
  if (value === APP_PATHS.login || value.startsWith(`${APP_PATHS.login}?`))
    return null
  return value
}

export function loginPath(returnTo?: string | null): string {
  const target = safeReturnTo(returnTo)
  return target ? `${APP_PATHS.login}?return_to=${encodeURIComponent(target)}` : APP_PATHS.login
}

/** Login path that returns to `url` (a full URL, e.g. a loader's `request.url`). */
export function loginPathFor(url: string): string {
  const { pathname, search } = new URL(url, 'http://localhost')
  return loginPath(`${pathname}${search}`)
}

/** Where a signed-in identity lands: the active (or first) account, or onboarding. */
export function homePath(identity: Identity): string {
  const account = identity.accounts.find(a => a.active) ?? identity.accounts[0]
  return account ? `/${account.slug}` : APP_PATHS.onboarding
}

/** After sign-in: onboarding first when there are no accounts (keeping return_to), else return_to or home. */
export function afterSignInPath(identity: Identity, returnTo: string | null): string {
  if (identity.accounts.length === 0) {
    return returnTo
      ? `${APP_PATHS.onboarding}?return_to=${encodeURIComponent(returnTo)}`
      : APP_PATHS.onboarding
  }
  return returnTo ?? homePath(identity)
}
