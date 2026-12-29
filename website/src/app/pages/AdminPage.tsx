import type { AdminStats } from '@/lib/api'
import { useLoaderData } from 'react-router'
import { StatCard } from '../components/SessionList'
import { formatCny, formatNumber } from '../format'
import { useT } from '../i18n'
import { withAuth } from '../loaders'

/** Mission Control Jobs stays on core (HTTP Basic auth), not behind the website. */
const JOBS_URL = `${import.meta.env.VITE_CORE_URL || (import.meta.env.DEV ? 'http://localhost:3000' : 'https://app.typo.yuler.cc')}/admin/jobs`

/** Staff only: core answers 403 for everyone else, which renders the not-found page. */
export function adminLoader({ request }: { request: Request }) {
  return withAuth(request, api => api.adminStats())
}

function TableHead({ columns }: { columns: string[] }) {
  return (
    <div className="grid gap-4 p-4 text-xs text-muted-foreground uppercase" style={{ gridTemplateColumns: `repeat(${columns.length}, minmax(0, 1fr))` }}>
      {columns.map((column, index) => <div key={column} className={index ? 'text-right' : ''}>{column}</div>)}
    </div>
  )
}

/** Port of core's admin/show + admin/stats/show on one page. */
export function AdminPage() {
  const t = useT()
  const stats = useLoaderData() as AdminStats

  return (
    <>
      <h1 className="mb-2 text-2xl font-bold tracking-tight">{t('admin.title')}</h1>
      <p className="mb-4 text-sm text-muted-foreground">{t('admin.subtitle')}</p>
      <div className="mb-10 flex gap-4 text-sm">
        <a href={JOBS_URL} title={t('admin.jobs_description')} className="text-muted-foreground underline underline-offset-4 hover:text-foreground">
          {t('admin.jobs')}
        </a>
      </div>

      <h2 className="mb-4 text-xl font-bold tracking-tight">{t('admin.stats')}</h2>
      <div className="mb-8 grid grid-cols-1 gap-4 sm:grid-cols-2">
        <StatCard label={t('admin.accounts')} value={formatNumber(stats.accounts_count)} />
        <StatCard label={t('admin.completions')} value={formatNumber(stats.completions_count)} />
        <StatCard
          label={t('admin.platform_ai_cost')}
          value={formatCny(stats.platform.cost_cny)}
          hint={`${t('admin.today_cost', { amount: formatCny(stats.platform_today.cost_cny) })} · ${t('admin.byok_estimated_cost', { amount: formatCny(stats.byok.cost_cny) })}`}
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

      <section className="mt-8">
        <h2 className="mb-4 text-xl font-bold tracking-tight">{t('admin.providers')}</h2>
        <div className="overflow-x-auto rounded-xl border">
          <TableHead columns={[t('admin.provider'), t('admin.total'), t('admin.today'), t('admin.tokens'), t('admin.cost_cny')]} />
          {stats.providers.map(provider => (
            <div key={provider.name} className="grid grid-cols-5 items-center gap-4 border-t p-4">
              <div className="flex items-center gap-2 font-medium">
                <span>{provider.name}</span>
                <span className="text-xs text-muted-foreground">
                  {provider.platform ? t('admin.provider_type_platform') : t('admin.provider_type_byok')}
                </span>
              </div>
              <div className="text-right">{formatNumber(provider.total_completions)}</div>
              <div className="text-right">{formatNumber(provider.today_completions)}</div>
              <div className="text-right">{formatNumber(provider.total_tokens)}</div>
              <div className="text-right">{formatCny(provider.cost_cny)}</div>
            </div>
          ))}
        </div>
      </section>

      <section className="mt-8">
        <h2 className="mb-4 text-xl font-bold tracking-tight">{t('admin.personal_accounts')}</h2>
        <div className="overflow-x-auto rounded-xl border">
          <TableHead columns={[t('admin.account'), t('admin.total'), t('admin.today'), t('admin.cost_cny')]} />
          {stats.personal_accounts.map(account => (
            <div key={account.slug} className="grid grid-cols-4 gap-4 border-t p-4">
              <div className="font-medium">{account.name}</div>
              <div className="text-right">{formatNumber(account.total_completions)}</div>
              <div className="text-right">{formatNumber(account.today_completions)}</div>
              <div className="text-right">{formatCny(account.cost_cny)}</div>
            </div>
          ))}
        </div>
      </section>
    </>
  )
}
