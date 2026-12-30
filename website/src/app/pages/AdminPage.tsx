import type { AdminStats } from '@/lib/api'
import { useLoaderData } from 'react-router'
import { PageHeader } from '../components/PageHeader'
import { PlatformUsageChart } from '../components/PlatformUsageChart'
import { StatCard } from '../components/SessionList'
import { formatCny, formatNumber } from '../format'
import { useT } from '../i18n'
import { withAuth } from '../loaders'

/** Mission Control Jobs is served by core (staff session cookie auth) and proxied at /admin/jobs. */
const JOBS_URL = '/admin/jobs'

/** Staff only: core answers 403 for everyone else, which renders the not-found page. */
export function adminLoader({ request }: { request: Request }) {
  return withAuth(request, api => api.adminStats())
}

/** Staff observability dashboard: platform stats, usage chart, and account breakdown. */
export function AdminPage() {
  const t = useT()
  const stats = useLoaderData() as AdminStats

  return (
    <>
      <PageHeader
        title={t('admin.title')}
        subtitle={t('admin.subtitle')}
        actions={(
          <a
            href={JOBS_URL}
            title={t('admin.jobs_description')}
            className="inline-flex h-7 items-center gap-1 rounded-md border border-border bg-panel px-2.5 text-xs font-medium text-muted-foreground transition-colors hover:bg-hover hover:text-foreground"
          >
            <span>{t('admin.jobs')}</span>
            <span aria-hidden="true" className="text-[10px] opacity-70">↗</span>
          </a>
        )}
      />

      <div className="mx-auto w-full max-w-5xl space-y-6 px-4 py-6 sm:px-6">
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
          <StatCard label={t('admin.accounts')} value={formatNumber(stats.accounts_count)} />
          <StatCard label={t('admin.completions')} value={formatNumber(stats.completions_count)} />
          <StatCard
            label={t('admin.platform_ai_cost')}
            value={formatCny(stats.platform.cost_cny)}
            hint={t('admin.today_cost', { amount: formatCny(stats.platform_today.cost_cny) })}
          />
          <StatCard
            label={t('admin.platform_tokens')}
            value={formatNumber(stats.platform.total_tokens)}
            hint={t('admin.token_breakdown', {
              input: formatNumber(stats.platform.input_tokens),
              output: formatNumber(stats.platform.output_tokens),
              cached: formatNumber(stats.platform.cached_tokens),
            })}
          />
        </div>

        <PlatformUsageChart daily={stats.platform_daily} />

        <section className="space-y-2.5">
          <h2 className="text-xs font-medium tracking-wide text-muted-foreground uppercase">
            {t('admin.personal_accounts')}
          </h2>
          <div className="overflow-x-auto rounded-lg border border-border bg-panel">
            <div className="min-w-[480px] divide-y divide-border">
              <div className="grid grid-cols-4 gap-4 bg-subtle/60 px-4 py-2.5 text-[11px] font-medium tracking-wide text-muted-foreground uppercase">
                <div>{t('admin.account')}</div>
                <div className="text-right">{t('admin.total')}</div>
                <div className="text-right">{t('admin.today')}</div>
                <div className="text-right">{t('admin.cost_cny')}</div>
              </div>
              {stats.personal_accounts.map(account => (
                <div key={account.slug} className="grid grid-cols-4 items-center gap-4 px-4 py-2.5 text-sm transition-colors hover:bg-hover/50">
                  <div className="min-w-0">
                    <div className="truncate font-medium">{account.name}</div>
                    <div className="font-mono-tabular truncate text-[11px] text-muted-foreground">
                      @
                      {account.slug}
                    </div>
                  </div>
                  <div className="font-mono-tabular text-right text-xs">{formatNumber(account.total_completions)}</div>
                  <div className="font-mono-tabular text-right text-xs">{formatNumber(account.today_completions)}</div>
                  <div className="font-mono-tabular text-right text-xs">{formatCny(account.cost_cny)}</div>
                </div>
              ))}
            </div>
          </div>
        </section>
      </div>
    </>
  )
}
