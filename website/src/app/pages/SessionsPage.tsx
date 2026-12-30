import type { Session } from '@/lib/api'
import { useEffect } from 'react'
import { useLoaderData, useParams } from 'react-router'
import { useAppShell, useIdentity } from '../components/AppShell'
import { PageHeader } from '../components/PageHeader'
import { SessionList } from '../components/SessionList'
import { useT } from '../i18n'
import { withAuth } from '../loaders'
import { NotFoundPage } from './NotFoundPage'

export function sessionsLoader({ request }: { request: Request }) {
  return withAuth(request, api => api.sessions())
}

/** Revokes `id`; also used by the dashboard's session list. */
export async function sessionsAction({ request }: { request: Request }) {
  const id = String((await request.formData()).get('id') ?? '')
  await withAuth(request, api => api.revokeSession(id))
  return null
}

/** Sessions belong to the identity; the slug only picks the shell's account. */
export function SessionsPage() {
  const t = useT()
  const { slug } = useParams()
  const identity = useIdentity()
  const { setSessionCount } = useAppShell()
  const sessions = useLoaderData() as Session[]

  useEffect(() => {
    setSessionCount(sessions.length)
  }, [sessions.length, setSessionCount])

  if (!identity.accounts.some(a => a.slug === slug))
    return <NotFoundPage />

  return (
    <>
      <PageHeader
        title={t('sessions.title')}
        subtitle={<span className="font-mono-tabular">{sessions.length}</span>}
      />
      <div className="mx-auto w-full max-w-5xl px-4 py-6 sm:px-6">
        <SessionList sessions={sessions} action={`/${slug}/sessions`} />
      </div>
    </>
  )
}
