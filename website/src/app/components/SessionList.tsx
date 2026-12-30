import type { Session } from '@/lib/api'
import { useFetcher } from 'react-router'
import { timeAgo } from '../format'
import { useLocale } from '../i18n'

/** Compact console row for an active session. Revoking posts to the `/:slug/sessions` route action. */
function SessionRow({ session, action }: { session: Session, action: string }) {
  const { locale, t } = useLocale()
  const fetcher = useFetcher()
  const revoking = fetcher.state !== 'idle'

  return (
    <div className="flex items-center justify-between gap-4 px-4 py-3 transition-colors hover:bg-hover/50">
      <div className="flex min-w-0 flex-col gap-1">
        <div className="flex flex-wrap items-center gap-2 text-sm font-medium" title={session.user_agent ?? undefined}>
          <span className="truncate">{session.user_agent_summary}</span>
          {session.kind === 'desktop' && session.desktop_version && (
            <span className="font-mono-tabular rounded border border-border bg-background px-1.5 py-0.5 text-[10.5px] font-normal text-muted-foreground">
              {session.desktop_version}
            </span>
          )}
          {session.current && (
            <span className="rounded bg-primary px-1.5 py-0.5 text-[10px] font-medium text-primary-foreground">
              {t('sessions.current')}
            </span>
          )}
        </div>
        <div className="font-mono-tabular flex flex-wrap items-center gap-x-2 gap-y-0.5 text-[11px] text-muted-foreground">
          <span className="rounded bg-subtle px-1.5 py-0.5 text-[10px] uppercase">{session.kind}</span>
          <span>{t('sessions.ip', { ip: session.ip_address ?? '—' })}</span>
          <span aria-hidden="true">·</span>
          <time dateTime={session.created_at}>{timeAgo(session.created_at, locale)}</time>
        </div>
      </div>

      {!session.current && (
        <fetcher.Form
          method="delete"
          action={action}
          className="shrink-0"
          onSubmit={(event) => {
            // eslint-disable-next-line no-alert -- keeps the native confirm of the Rails page
            if (!window.confirm(t('sessions.confirm_revoke')))
              event.preventDefault()
          }}
        >
          <input type="hidden" name="id" value={session.id} />
          <button
            type="submit"
            disabled={revoking}
            className="inline-flex h-7 cursor-pointer items-center justify-center rounded-md border border-border-strong bg-background px-2.5 text-xs font-medium text-muted-foreground transition-colors hover:bg-subtle hover:text-foreground disabled:cursor-not-allowed disabled:opacity-50"
          >
            {t('sessions.revoke')}
          </button>
        </fetcher.Form>
      )}
    </div>
  )
}

export function SessionList({ sessions, action }: { sessions: Session[], action: string }) {
  const { t } = useLocale()
  if (sessions.length === 0) {
    return (
      <div className="rounded-lg border border-border bg-panel px-4 py-8 text-center text-xs text-muted-foreground">
        {t('sessions.empty')}
      </div>
    )
  }

  return (
    <div className="divide-y divide-border overflow-hidden rounded-lg border border-border bg-panel">
      {sessions.map(session => <SessionRow key={session.id} session={session} action={action} />)}
    </div>
  )
}

export function StatCard({ label, value, hint }: { label: string, value: string, hint?: string }) {
  return (
    <div className="flex flex-col justify-between rounded-lg border border-border bg-panel p-4">
      <div className="text-[11px] font-medium tracking-wide text-muted-foreground uppercase">{label}</div>
      <div className="font-mono-tabular mt-2 text-2xl font-semibold tracking-tight">{value}</div>
      {hint && <div className="font-mono-tabular mt-1.5 text-[11px] text-muted-foreground">{hint}</div>}
    </div>
  )
}
