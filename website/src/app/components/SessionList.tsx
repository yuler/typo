import type { Session } from '@/lib/api'
import { useFetcher } from 'react-router'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { timeAgo } from '../format'
import { useLocale } from '../i18n'

/** Port of core's my/sessions/_session partial. Revoking posts to the `/:slug/sessions` route action. */
function SessionRow({ session, action }: { session: Session, action: string }) {
  const { locale, t } = useLocale()
  const fetcher = useFetcher()
  const revoking = fetcher.state !== 'idle'

  return (
    <div className="relative flex items-end justify-between gap-4 rounded-xl border bg-card p-6 shadow-sm">
      {session.current && (
        <Badge className="absolute top-2 right-2">{t('sessions.current')}</Badge>
      )}
      <div className={`flex min-w-0 flex-col gap-1 ${session.current ? 'pt-2' : ''}`}>
        <div className="flex items-center gap-2 text-base font-bold" title={session.user_agent ?? undefined}>
          <span className="truncate">{session.user_agent_summary}</span>
          {session.kind === 'desktop' && session.desktop_version && (
            <Badge variant="secondary" className="font-mono font-normal">{session.desktop_version}</Badge>
          )}
        </div>
        <div className="mt-1 flex flex-wrap items-center gap-x-1.5 gap-y-1 text-sm text-muted-foreground">
          <Badge variant="secondary" className="font-mono uppercase">{session.kind}</Badge>
          <span>{t('sessions.ip', { ip: session.ip_address ?? '—' })}</span>
          <span aria-hidden="true">•</span>
          <time dateTime={session.created_at}>{timeAgo(session.created_at, locale)}</time>
        </div>
      </div>
      {!session.current && (
        <fetcher.Form
          method="delete"
          action={action}
          onSubmit={(event) => {
            // eslint-disable-next-line no-alert -- keeps the native confirm of the Rails page
            if (!window.confirm(t('sessions.confirm_revoke')))
              event.preventDefault()
          }}
        >
          <input type="hidden" name="id" value={session.id} />
          <Button type="submit" variant="secondary" size="sm" disabled={revoking}>
            {t('sessions.revoke')}
          </Button>
        </fetcher.Form>
      )}
    </div>
  )
}

export function SessionList({ sessions, action }: { sessions: Session[], action: string }) {
  return (
    <div className="flex flex-col gap-4">
      {sessions.map(session => <SessionRow key={session.id} session={session} action={action} />)}
    </div>
  )
}

export function StatCard({ label, value, hint }: { label: string, value: string, hint?: string }) {
  return (
    <div className="rounded-xl border p-6">
      <div className="mb-2 text-xs text-muted-foreground uppercase">{label}</div>
      <div className="text-3xl font-bold tracking-tight">{value}</div>
      {hint && <div className="mt-2 text-xs text-muted-foreground">{hint}</div>}
    </div>
  )
}
