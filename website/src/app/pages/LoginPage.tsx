import type { FormEvent } from 'react'
import { MailIcon } from 'lucide-react'
import { useState } from 'react'
import { redirect, useNavigate, useSearchParams } from 'react-router'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { api, ApiError, quietApi } from '@/lib/api'
import { writeAuthSummary } from '@/lib/auth-cache'
import { CenteredCard, FormError } from '../components/CenteredCard'
import { useT } from '../i18n'
import { afterSignInPath, safeReturnTo } from '../paths'

/** Signed-in visitors skip the form: back to `return_to`, else their account (or onboarding). */
export async function loginLoader({ request }: { request: Request }) {
  const returnTo = safeReturnTo(new URL(request.url).searchParams.get('return_to'))
  try {
    const identity = await quietApi.identity()
    writeAuthSummary(identity)
    return redirect(afterSignInPath(identity, returnTo))
  }
  catch (error) {
    if (error instanceof ApiError && error.status === 401)
      return null
    throw error
  }
}

export function LoginPage() {
  const t = useT()
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const returnTo = safeReturnTo(searchParams.get('return_to'))

  const [step, setStep] = useState<'email' | 'code'>('email')
  const [email, setEmail] = useState('')
  const [code, setCode] = useState('')
  const [devCode, setDevCode] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [pending, setPending] = useState(false)

  function errorMessage(err: unknown, fallback: Parameters<typeof t>[0]) {
    if (err instanceof ApiError && err.status === 429)
      return t('login.error.rate_limited')
    if (err instanceof ApiError && err.status === 422)
      return t(fallback)
    return t('app.error.generic')
  }

  async function submitEmail(event: FormEvent) {
    event.preventDefault()
    setPending(true)
    setError(null)
    try {
      const result = await api.requestCode(email.trim())
      setEmail(result.email)
      setDevCode(result.devCode)
      setCode('')
      setStep('code')
    }
    catch (err) {
      setError(errorMessage(err, 'login.error.invalid_email'))
    }
    finally {
      setPending(false)
    }
  }

  async function submitCode(event: FormEvent) {
    event.preventDefault()
    setPending(true)
    setError(null)
    try {
      const identity = await api.verifyCode(code.trim())
      writeAuthSummary(identity)
      navigate(afterSignInPath(identity, returnTo), { replace: true })
    }
    catch (err) {
      setError(errorMessage(err, 'login.error.invalid_code'))
      setPending(false)
    }
  }

  if (step === 'code') {
    return (
      <CenteredCard
        title={t('login.code.title')}
        description={t('login.code.subtitle')}
        icon={<MailIcon className="size-6" />}
      >
        <form onSubmit={submitCode} className="flex flex-col gap-4">
          <Input
            name="code"
            required
            autoFocus
            maxLength={6}
            autoComplete="one-time-code"
            placeholder="••••••"
            aria-label={t('login.code.title')}
            value={code}
            onChange={event => setCode(event.target.value)}
            className="h-10 text-center font-mono text-lg tracking-widest"
          />
          <FormError>{error}</FormError>
          <Button type="submit" size="lg" disabled={pending}>{t('login.code.submit')}</Button>
          <Button
            type="button"
            variant="link"
            className="text-muted-foreground"
            onClick={() => {
              setStep('email')
              setError(null)
            }}
          >
            {t('login.code.change_email')}
          </Button>
        </form>

        {devCode && (
          <div className="mt-6 rounded-md border border-dashed bg-muted p-4">
            <p className="mb-1 text-xs font-bold text-muted-foreground uppercase">{t('login.code.dev_code')}</p>
            <code className="font-mono text-lg font-bold tracking-widest">{devCode}</code>
          </div>
        )}
      </CenteredCard>
    )
  }

  return (
    <CenteredCard title={t('login.title')} description={t('login.subtitle')}>
      <form onSubmit={submitEmail} className="flex flex-col gap-4">
        <Input
          type="email"
          name="email"
          required
          autoFocus
          autoComplete="email"
          placeholder={t('login.email_placeholder')}
          aria-label={t('login.email_placeholder')}
          value={email}
          onChange={event => setEmail(event.target.value)}
          className="h-10"
        />
        <FormError>{error}</FormError>
        <Button type="submit" size="lg" disabled={pending}>{t('login.submit')}</Button>
      </form>
    </CenteredCard>
  )
}
