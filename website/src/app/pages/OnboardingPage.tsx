import { useState } from 'react'
import { Form, Navigate, redirect, useActionData, useNavigation, useSearchParams } from 'react-router'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { ApiError } from '@/lib/api'
import { useIdentity } from '../components/AppShell'
import { CenteredCard } from '../components/CenteredCard'
import { useT } from '../i18n'
import { withAuth } from '../loaders'
import { safeReturnTo } from '../paths'

type SignupErrors = Record<string, string[]>

/** Same preview as core's input-slug Stimulus controller (core parameterizes the username). */
function slugPreview(value: string): string {
  return value.trim().normalize('NFD').replace(/[\u0300-\u036F]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '')
}

export async function onboardingAction({ request }: { request: Request }) {
  const form = await request.formData()
  const returnTo = safeReturnTo(new URL(request.url).searchParams.get('return_to'))
  try {
    const account = await withAuth(request, api => api.onboard({
      username: String(form.get('username') ?? ''),
      nickname: String(form.get('nickname') ?? ''),
    }))
    return redirect(returnTo ?? `/${account.slug}`)
  }
  catch (error) {
    if (error instanceof ApiError && error.status === 422)
      return { errors: (error.body?.errors ?? {}) as SignupErrors }
    if (error instanceof ApiError && error.status === 409 && error.body?.account?.slug)
      return redirect(returnTo ?? `/${error.body.account.slug}`)
    throw error
  }
}

/** Port of core's onboardings/new: prefill nickname from the email, username `nickname-NNNN`. */
export function OnboardingPage() {
  const t = useT()
  const identity = useIdentity()
  const [searchParams] = useSearchParams()
  const returnTo = safeReturnTo(searchParams.get('return_to'))
  const actionData = useActionData() as { errors: SignupErrors } | undefined
  const submitting = useNavigation().state === 'submitting'

  const nickname = identity.email.split('@')[0] ?? ''
  const [initialUsername] = useState(() => `${nickname}-${Math.floor(1000 + Math.random() * 9000)}`)
  const [username, setUsername] = useState(initialUsername)

  const personal = identity.accounts.find(a => a.personal)
  if (personal)
    return <Navigate to={returnTo ?? `/${personal.slug}`} replace />

  const fieldLabels: Record<string, string> = { username: t('onboarding.username'), nickname: t('onboarding.nickname') }
  const messages = Object.entries(actionData?.errors ?? {}).flatMap(([field, list]) =>
    list.map(message => (field === 'base' ? message : `${fieldLabels[field] ?? field} ${message}`)))

  return (
    <CenteredCard title={t('onboarding.title')} description={t('onboarding.subtitle')} className="max-w-md">
      <Form method="post" className="flex flex-col gap-4 text-left">
        {messages.length > 0 && (
          <ul role="alert" className="list-none rounded-md bg-red-50 p-4 text-sm text-red-500 dark:bg-red-950/40 dark:text-red-400">
            {messages.map(message => <li key={message}>{message}</li>)}
          </ul>
        )}

        <div className="flex flex-col gap-1.5">
          <Label htmlFor="username">{t('onboarding.username')}</Label>
          <p className="text-xs text-muted-foreground">{t('onboarding.username_description')}</p>
          <Input
            id="username"
            name="username"
            required
            autoFocus
            autoComplete="username"
            placeholder={t('onboarding.username_placeholder')}
            value={username}
            onChange={event => setUsername(event.target.value)}
          />
          <p className="mt-1 text-xs text-muted-foreground">
            {window.location.host}
            /
            <span>{slugPreview(username) || initialUsername}</span>
          </p>
        </div>

        <div className="flex flex-col gap-1.5">
          <Label htmlFor="nickname">{t('onboarding.nickname')}</Label>
          <p className="text-xs text-muted-foreground">{t('onboarding.nickname_description')}</p>
          <Input id="nickname" name="nickname" required defaultValue={nickname} placeholder={t('onboarding.nickname_placeholder')} />
          <p className="mt-1 text-xs text-muted-foreground">{t('onboarding.nickname_hint')}</p>
        </div>

        <Button type="submit" size="lg" className="mt-2" disabled={submitting}>{t('onboarding.submit')}</Button>
      </Form>
    </CenteredCard>
  )
}
