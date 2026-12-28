import type { Session } from '@/lib/api'
import { useLoaderData, useParams } from 'react-router'
import { useIdentity } from '../components/AppShell'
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

/** Port of core's my/sessions/index. Sessions belong to the identity; the slug only picks the shell's account. */
export function SessionsPage() {
  const t = useT()
  const { slug } = useParams()
  const identity = useIdentity()
  const sessions = useLoaderData() as Session[]

  if (!identity.accounts.some(a => a.slug === slug))
    return <NotFoundPage />

  return (
    <>
      <h1 className="mb-8 text-2xl font-bold tracking-tight">{t('sessions.title')}</h1>
      <SessionList sessions={sessions} action={`/${slug}/sessions`} />
    </>
  )
}
