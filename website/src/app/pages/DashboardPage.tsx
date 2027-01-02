import type { AccountStats, Session } from '@/lib/api'
import { useEffect } from 'react'
import { Link, useLoaderData, useParams } from 'react-router'
import { AccountAvatar, useAppShell, useCurrentAccount, useIdentity } from '../components/AppShell'
import { PageHeader } from '../components/PageHeader'
import { SessionList, StatCard } from '../components/SessionList'
import { formatCny, formatNumber } from '../format'
import { useT } from '../i18n'
import { withAuth } from '../loaders'

interface DashboardData {
  stats: AccountStats
  sessions: Session[]
}

export async function dashboardLoader({ request, params }: { request: Request, params: { slug?: string } }): Promise<DashboardData> {
  const [stats, sessions] = await withAuth(request, api => Promise.all([api.accountStats(params.slug!), api.sessions()]))
  return { stats, sessions }
}

/** Account overview page: KPI metrics and active sessions. */
export function DashboardPage() {
  const t = useT()
  const { slug } = useParams()
  const identity = useIdentity()
  const account = useCurrentAccount()
  const { setSessionCount } = useAppShell()
  const { stats, sessions } = useLoaderData() as DashboardData
  const { platform, byok } = stats.ai

  useEffect(() => {
    setSessionCount(sessions.length)
  }, [sessions.length, setSessionCount])

  return (
    <>
      <PageHeader
        title={t('app.nav.overview')}
        subtitle={account ? `@${account.slug}` : undefined}
      />

      <div className="mx-auto w-full max-w-5xl space-y-6 px-4 py-6 sm:px-6">
        <div className="flex items-center justify-between gap-4 rounded-lg border border-border bg-panel px-4 py-3.5">
          <div className="flex min-w-0 items-center gap-3">
            {account && <AccountAvatar account={account} name={account.user.name || identity.name} className="size-9 shrink-0" />}
            <div className="min-w-0">
              <div className="truncate text-sm font-semibold tracking-tight">
                {account?.user.name ?? identity.name}
              </div>
              <div className="truncate text-xs text-muted-foreground">{identity.email}</div>
            </div>
          </div>
          {account && (
            <span className="font-mono-tabular hidden shrink-0 rounded border border-border bg-background px-2 py-0.5 text-[11px] text-muted-foreground sm:inline-flex">
              @
              {account.slug}
            </span>
          )}
        </div>

        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
          <StatCard label={t('dashboard.total_refinements')} value={formatNumber(stats.completions)} />
          <StatCard label={t('dashboard.slash_prompts')} value={formatNumber(stats.slash_prompts)} />
          <StatCard
            label={t('dashboard.typo_ai_cost')}
            value={formatCny(platform.cost_cny)}
            hint={t('dashboard.tokens_summary', { total: formatNumber(platform.total_tokens), cached: formatNumber(platform.cached_tokens) })}
          />
          <StatCard
            label={t('dashboard.byok_ai_cost')}
            value={formatCny(byok.cost_cny)}
            hint={t('dashboard.tokens_summary', { total: formatNumber(byok.total_tokens), cached: formatNumber(byok.cached_tokens) })}
          />
        </div>

        <section className="space-y-2.5">
          <div className="flex items-center justify-between">
            <h2 className="text-xs font-medium tracking-wide text-muted-foreground uppercase">
              {t('dashboard.my_sessions')}
            </h2>
            <Link
              to={`/${slug}/sessions`}
              className="text-xs text-muted-foreground transition-colors hover:text-foreground"
            >
              {t('dashboard.manage_sessions')}
              {' '}
              →
            </Link>
          </div>
          <SessionList sessions={sessions} action={`/${slug}/sessions`} />
        </section>
      </div>
    </>
  )
}
