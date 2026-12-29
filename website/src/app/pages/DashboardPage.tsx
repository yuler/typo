import type { AccountStats, Session } from '@/lib/api'
import { Link, useLoaderData, useParams } from 'react-router'
import { AccountAvatar, useCurrentAccount, useIdentity } from '../components/AppShell'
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

/** Port of core's dashboards/show. */
export function DashboardPage() {
  const t = useT()
  const { slug } = useParams()
  const identity = useIdentity()
  const account = useCurrentAccount()
  const { stats, sessions } = useLoaderData() as DashboardData
  const { platform, byok } = stats.ai

  return (
    <>
      <div className="mb-8 flex items-center gap-3">
        {account && <AccountAvatar account={account} className="size-10 shadow-sm" />}
        <div className="flex flex-col">
          <h1 className="text-lg leading-tight font-bold tracking-tight">{account?.user.name ?? identity.name}</h1>
          <div className="text-xs text-muted-foreground">{identity.email}</div>
        </div>
      </div>

      <div className="mb-8 grid grid-cols-1 gap-4 sm:grid-cols-2">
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

      <section className="mt-8">
        <div className="mb-4 flex items-center justify-between">
          <h2 className="text-xl font-bold tracking-tight">{t('dashboard.my_sessions')}</h2>
          <Link to={`/${slug}/sessions`} className="text-sm text-muted-foreground hover:text-foreground">
            {t('dashboard.manage_sessions')}
          </Link>
        </div>
        <SessionList sessions={sessions} action={`/${slug}/sessions`} />
      </section>
    </>
  )
}
