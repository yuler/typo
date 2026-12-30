import type { PlatformDailyUsage } from '@/lib/api'
import { useMemo, useState } from 'react'
import { formatCny, formatNumber } from '../format'
import { useT } from '../i18n'

type ChartRange = '7d' | '30d' | 'all'
type ChartMetric = 'tokens' | 'cost' | 'completions'

const DAY_MS = 24 * 60 * 60 * 1000

function pad2(n: number): string {
  return String(n).padStart(2, '0')
}

/** Buckets are grouped by UTC date on the server, so "today" must be the UTC date too. */
function utcTodayIso(): string {
  const now = new Date()
  return `${now.getUTCFullYear()}-${pad2(now.getUTCMonth() + 1)}-${pad2(now.getUTCDate())}`
}

function parseUtcDate(iso: string): number {
  const [y, m, d] = iso.split('-').map(Number)
  return Date.UTC(y, m - 1, d)
}

function formatUtcDate(ms: number): string {
  const d = new Date(ms)
  return `${d.getUTCFullYear()}-${pad2(d.getUTCMonth() + 1)}-${pad2(d.getUTCDate())}`
}

function buildDailyBuckets(daily: PlatformDailyUsage[], range: ChartRange): PlatformDailyUsage[] {
  const byDate = new Map(daily.map(item => [item.date, item]))
  const today = utcTodayIso()
  const lastDataDate = daily.length > 0 ? daily[daily.length - 1].date : today
  const endIso = lastDataDate > today ? lastDataDate : today
  const endMs = parseUtcDate(endIso)

  let startMs: number
  if (range === '7d') {
    startMs = endMs - 6 * DAY_MS
  }
  else if (range === '30d') {
    startMs = endMs - 29 * DAY_MS
  }
  else {
    if (daily.length === 0)
      return []
    startMs = parseUtcDate(daily[0].date)
  }

  const buckets: PlatformDailyUsage[] = []
  for (let ms = startMs; ms <= endMs; ms += DAY_MS) {
    const date = formatUtcDate(ms)
    buckets.push(byDate.get(date) ?? {
      date,
      completions: 0,
      input_tokens: 0,
      output_tokens: 0,
      cached_tokens: 0,
      total_tokens: 0,
      cost_cny: 0,
    })
  }
  return buckets
}

function metricValue(bucket: PlatformDailyUsage, metric: ChartMetric): number {
  if (metric === 'cost')
    return bucket.cost_cny
  if (metric === 'completions')
    return bucket.completions
  return bucket.total_tokens
}

export function PlatformUsageChart({ daily }: { daily: PlatformDailyUsage[] }) {
  const t = useT()
  const [range, setRange] = useState<ChartRange>('30d')
  const [metric, setMetric] = useState<ChartMetric>('tokens')
  const [hoveredDate, setHoveredDate] = useState<string | null>(null)

  const buckets = useMemo(() => buildDailyBuckets(daily, range), [daily, range])
  const maxVal = useMemo(() => Math.max(0, ...buckets.map(b => metricValue(b, metric))), [buckets, metric])
  const totalCompletions = useMemo(() => buckets.reduce((sum, b) => sum + b.completions, 0), [buckets])
  const hovered = buckets.find(b => b.date === hoveredDate) ?? null

  const showLabelEvery = buckets.length <= 10
    ? 1
    : buckets.length <= 24
      ? 3
      : Math.ceil(buckets.length / 8)

  const metricOptions: { value: ChartMetric, label: string }[] = [
    { value: 'tokens', label: t('admin.metric_tokens') },
    { value: 'cost', label: t('admin.metric_cost') },
    { value: 'completions', label: t('admin.metric_completions') },
  ]

  const rangeOptions: { value: ChartRange, label: string }[] = [
    { value: '7d', label: t('admin.range_7d') },
    { value: '30d', label: t('admin.range_30d') },
    { value: 'all', label: t('admin.range_all') },
  ]

  return (
    <section className="mt-8">
      <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
        <div>
          <h2 className="text-xl font-bold tracking-tight">{t('admin.daily_usage')}</h2>
          <p className="text-xs text-muted-foreground">{t('admin.daily_usage_subtitle')}</p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="inline-flex rounded-lg border bg-card p-0.5">
            {metricOptions.map(opt => (
              <button
                key={opt.value}
                type="button"
                onClick={() => setMetric(opt.value)}
                className={`rounded-md px-2.5 py-1 text-xs font-medium transition-colors ${
                  metric === opt.value
                    ? 'bg-accent text-accent-foreground'
                    : 'text-muted-foreground hover:text-foreground'
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>

          <div className="inline-flex rounded-lg border bg-card p-0.5">
            {rangeOptions.map(opt => (
              <button
                key={opt.value}
                type="button"
                onClick={() => setRange(opt.value)}
                className={`rounded-md px-2.5 py-1 text-xs font-medium transition-colors ${
                  range === opt.value
                    ? 'bg-primary text-primary-foreground'
                    : 'text-muted-foreground hover:text-foreground'
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>
        </div>
      </div>

      <div className="rounded-xl border bg-card p-4">
        <div className="mb-3 flex min-h-6 flex-wrap items-center justify-end text-xs text-muted-foreground">
          {hovered
            ? (
                <span className="inline-flex flex-wrap items-center gap-2 rounded-md bg-muted/70 px-2.5 py-1 text-foreground">
                  <span className="font-medium">{hovered.date}</span>
                  <span>{t('admin.chart_completions', { count: formatNumber(hovered.completions) })}</span>
                  <span>
                    {t('admin.token_breakdown', {
                      input: formatNumber(hovered.input_tokens),
                      output: formatNumber(hovered.output_tokens),
                      cached: formatNumber(hovered.cached_tokens),
                    })}
                  </span>
                  <span className="font-medium text-primary">{formatCny(hovered.cost_cny)}</span>
                </span>
              )
            : totalCompletions > 0
              ? (
                  <span>{t('admin.chart_hover_hint')}</span>
                )
              : (
                  <span>{t('admin.chart_empty')}</span>
                )}
        </div>

        {buckets.length > 0
          ? (
              <div className="flex h-32 items-end gap-1 pt-2">
                {buckets.map((bucket, idx) => {
                  const val = metricValue(bucket, metric)
                  const heightPct = val > 0 && maxVal > 0 ? Math.max(8, Math.round((val / maxVal) * 100)) : 2
                  const isHovered = hoveredDate === bucket.date
                  const showTick = idx === 0 || idx === buckets.length - 1 || idx % showLabelEvery === 0

                  return (
                    <div
                      key={bucket.date}
                      className="group relative flex h-full min-w-0 flex-1 flex-col items-center justify-end"
                      onMouseEnter={() => setHoveredDate(bucket.date)}
                      onMouseLeave={() => setHoveredDate(null)}
                    >
                      <div className="flex h-24 w-full items-end justify-center px-0.5">
                        <div
                          className={`w-full max-w-7 rounded-t transition-colors ${
                            val === 0
                              ? 'bg-muted/70'
                              : isHovered
                                ? 'bg-primary'
                                : 'bg-primary/70 group-hover:bg-primary'
                          }`}
                          style={{ height: `${heightPct}%` }}
                        />
                      </div>
                      <span className="mt-1.5 h-4 truncate text-[10px] text-muted-foreground">
                        {showTick ? bucket.date.slice(5) : ''}
                      </span>
                    </div>
                  )
                })}
              </div>
            )
          : (
              <div className="flex h-32 items-center justify-center text-xs text-muted-foreground">
                {t('admin.chart_empty')}
              </div>
            )}
      </div>
    </section>
  )
}
