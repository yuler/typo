import type { DeviceAuthorization } from '@/lib/api'
import { Form, useActionData, useLoaderData, useNavigation } from 'react-router'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { ApiError } from '@/lib/api'
import { CenteredCard, FormError } from '../components/CenteredCard'
import { useT } from '../i18n'
import { withAuth } from '../loaders'

interface DeviceLoaderData {
  code: string | null
  authorization: DeviceAuthorization | null
}

function codeFrom(request: Request): string | null {
  return new URL(request.url).searchParams.get('code')?.trim().toUpperCase() || null
}

/** `/device?code=…` (the CLI's verification_uri). Requires sign-in; login returns here. */
export async function deviceLoader({ request }: { request: Request }): Promise<DeviceLoaderData> {
  const code = codeFrom(request)
  // Even without a code, make sure the visitor is signed in before showing the form.
  if (!code) {
    await withAuth(request, api => api.identity())
    return { code, authorization: null }
  }
  try {
    return { code, authorization: await withAuth(request, api => api.deviceAuthorization(code)) }
  }
  catch (error) {
    if (error instanceof ApiError && error.status === 404)
      return { code, authorization: null }
    throw error
  }
}

export async function deviceAction({ request }: { request: Request }) {
  const code = codeFrom(request)
  const decision = (await request.formData()).get('decision') === 'approve' ? 'approve' : 'deny'
  if (!code)
    return { error: true }
  try {
    await withAuth(request, api => api.decideDeviceAuthorization(code, decision))
    return { error: false }
  }
  catch (error) {
    // 422: no longer pending; the revalidated loader shows the current status.
    if (error instanceof ApiError && (error.status === 422 || error.status === 404))
      return { error: false }
    throw error
  }
}

function CodePrompt({ code, text }: { code: string, text: string }) {
  const [before, after] = text.split('{code}')
  return (
    <p className="mb-8 text-center leading-relaxed">
      {before}
      <strong className="rounded bg-muted px-2 py-0.5 font-mono">{code}</strong>
      {after}
    </p>
  )
}

/** Port of core's devices/authorizations/show. */
export function DevicePage() {
  const t = useT()
  const { code, authorization } = useLoaderData() as DeviceLoaderData
  const actionData = useActionData() as { error: boolean } | undefined
  const busy = useNavigation().state !== 'idle'

  if (authorization && authorization.status !== 'pending') {
    const message = {
      approved: t('device.approved'),
      // The device already exchanged the approved code for a token.
      consumed: t('device.approved'),
      denied: t('device.denied'),
      expired: t('device.expired'),
    }[authorization.status]
    return (
      <CenteredCard title={t('device.title')} className="max-w-md">
        <p className="leading-relaxed">{message}</p>
        {authorization.status !== 'expired' && <p className="mt-2 text-sm text-muted-foreground">{t('device.done_hint')}</p>}
      </CenteredCard>
    )
  }

  if (authorization) {
    return (
      <CenteredCard title={t('device.title')} className="max-w-md">
        <CodePrompt code={authorization.user_code} text={t('device.prompt_with_code', { code: '{code}' })} />
        <Form method="post" className="flex gap-4">
          <Button type="submit" name="decision" value="approve" size="lg" className="flex-1" disabled={busy}>
            {t('device.approve')}
          </Button>
          <Button type="submit" name="decision" value="deny" variant="secondary" size="lg" className="flex-1" disabled={busy}>
            {t('device.deny')}
          </Button>
        </Form>
        {actionData?.error && <FormError>{t('app.error.generic')}</FormError>}
      </CenteredCard>
    )
  }

  return (
    <CenteredCard title={t('device.title')} className="max-w-md">
      <p className="mb-4 text-center text-sm text-muted-foreground">{t('device.prompt_enter_code')}</p>
      <Form method="get" className="flex gap-2">
        <Input
          name="code"
          required
          autoFocus
          defaultValue={code ?? ''}
          aria-label={t('device.title')}
          placeholder={t('device.placeholder_code')}
          className="h-9 flex-1 text-center font-mono"
        />
        <Button type="submit" size="lg">{t('device.next')}</Button>
      </Form>
      {code && <div className="mt-4"><FormError>{t('device.not_found')}</FormError></div>}
    </CenteredCard>
  )
}
