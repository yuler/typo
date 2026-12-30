import type { PlatformDailyUsage } from '@/lib/api'
import { useMemo, useState } from 'react'
import { formatCny, formatNumber } from '../format'
import { useT } from '../i18n'

export type ChartRange = '7d' | '30d' | 'all'
export type ChartMetric = 'tokens' | 'cost' | 'completions'
export type ChartGranularity = 'day' | 'week' | 'month'

export interface UsageBucket {
  key: string
  startDate: string
  endDate: string
  completions: number
  input_tokens: number
  output_tokens: number
  cached_tokens: number
  total_tokens: number
  cost_cny: number
}

export interface UsageSeries {
  granularity: ChartGranularity
  buckets: UsageBucket[]
}

export interface AxisTick {
  key: string
  label: string
}

const DAY_MS = 24 * 60 * 60 * 1000
const DAILY_MAX_DAYS = 60
const WEEKLY_MAX_DAYS = 365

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

function utcWeekStartIso(ms: number): string {
  const dow = new Date(ms).getUTCDay()
  const offsetToMonday = (dow + 6) % 7
  return formatUtcDate(ms - offsetToMonday * DAY_MS)
}

export function buildUsageSeries(
  daily: PlatformDailyUsage[],
  range: ChartRange,
  todayIso: string = utcTodayIso(),
): UsageSeries {
  const byDate = new Map(daily.map(item => [item.date, item]))
  let firstDataDate: string | null = null
  let lastDataDate: string | null = null
  for (const item of daily) {
    if (firstDataDate === null || item.date < firstDataDate)
      firstDataDate = item.date
    if (lastDataDate === null || item.date > lastDataDate)
      lastDataDate = item.date
  }

  const endIso = lastDataDate !== null && lastDataDate > todayIso ? lastDataDate : todayIso
  const endMs = parseUtcDate(endIso)

  let startMs: number
  if (range === '7d') {
    startMs = endMs - 6 * DAY_MS
  }
  else if (range === '30d') {
    startMs = endMs - 29 * DAY_MS
  }
  else {
    if (firstDataDate === null)
      return { granularity: 'day', buckets: [] }
    startMs = parseUtcDate(firstDataDate)
  }

  const totalDays = Math.floor((endMs - startMs) / DAY_MS) + 1
  const granularity: ChartGranularity = range !== 'all' || totalDays <= DAILY_MAX_DAYS
    ? 'day'
    : totalDays <= WEEKLY_MAX_DAYS
      ? 'week'
      : 'month'

  const buckets: UsageBucket[] = []
  for (let ms = startMs; ms <= endMs; ms += DAY_MS) {
    const date = formatUtcDate(ms)
    const key = granularity === 'day'
      ? date
      : granularity === 'week'
        ? utcWeekStartIso(ms)
        : date.slice(0, 7)

    let bucket = buckets[buckets.length - 1]
    if (!bucket || bucket.key !== key) {
      bucket = {
        key,
        startDate: date,
        endDate: date,
        completions: 0,
        input_tokens: 0,
        output_tokens: 0,
        cached_tokens: 0,
        total_tokens: 0,
        cost_cny: 0,
      }
      buckets.push(bucket)
    }
    else {
      bucket.endDate = date
    }

    const dayUsage = byDate.get(date)
    if (dayUsage) {
      bucket.completions += dayUsage.completions
      bucket.input_tokens += dayUsage.input_tokens
      bucket.output_tokens += dayUsage.output_tokens
      bucket.cached_tokens += dayUsage.cached_tokens
      bucket.total_tokens += dayUsage.total_tokens
      bucket.cost_cny += dayUsage.cost_cny
    }
  }

  return { granularity, buckets }
}

export function formatBucketHoverLabel(bucket: UsageBucket, granularity: ChartGranularity): string {
  if (granularity === 'month')
    return bucket.key
  if (granularity === 'day' || bucket.startDate === bucket.endDate)
    return bucket.startDate
  if (bucket.startDate.slice(0, 4) === bucket.endDate.slice(0, 4))
    return `${bucket.startDate} ~ ${bucket.endDate.slice(5)}`
  return `${bucket.startDate} ~ ${bucket.endDate}`
}

export function buildAxisTicks(buckets: UsageBucket[], granularity: ChartGranularity, maxTicks = 6): AxisTick[] {
  if (buckets.length === 0)
    return []

  const spansMultipleYears = buckets[0].startDate.slice(0, 4) !== buckets[buckets.length - 1].endDate.slice(0, 4)
  const formatDate = (iso: string) => spansMultipleYears ? iso.slice(2) : iso.slice(5)

  const indices: number[] = []
  if (buckets.length <= Math.max(maxTicks, 7)) {
    for (let i = 0; i < buckets.length; i++)
      indices.push(i)
  }
  else {
    const lastIdx = buckets.length - 1
    for (let i = 0; i < maxTicks; i++) {
      const idx = Math.round((i * lastIdx) / (maxTicks - 1))
      if (indices[indices.length - 1] !== idx)
        indices.push(idx)
    }
  }

  return indices.map((idx, tickIdx) => {
    const bucket = buckets[idx]
    const isLast = tickIdx === indices.length - 1
    const label = granularity === 'month'
      ? bucket.key
      : formatDate(isLast && granularity === 'week' ? bucket.endDate : bucket.startDate)
    return { key: bucket.key, label }
  })
}

function metricValue(bucket: UsageBucket, metric: ChartMetric): number {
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
  const [hoveredKey, setHoveredKey] = useState<string | null>(null)

  const { granularity, buckets } = useMemo(() => buildUsageSeries(daily, range), [daily, range])
  const maxVal = useMemo(() => Math.max(0, ...buckets.map(b => metricValue(b, metric))), [buckets, metric])
  const totalCompletions = useMemo(() => buckets.reduce((sum, b) => sum + b.completions, 0), [buckets])
  const hovered = buckets.find(b => b.key === hoveredKey) ?? null
  const axisTicks = useMemo(() => buildAxisTicks(buckets, granularity), [buckets, granularity])

  const barGapClass = buckets.length <= 14
    ? 'gap-1.5'
    : buckets.length <= 35
      ? 'gap-1'
      : buckets.length <= 60
        ? 'gap-0.5'
        : 'gap-px'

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
    <section className="space-y-2.5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h2 className="text-xs font-medium tracking-wide text-muted-foreground uppercase">{t('admin.daily_usage')}</h2>
          <p className="text-xs text-muted-foreground">{t('admin.daily_usage_subtitle')}</p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="inline-flex rounded-md border border-border bg-panel p-0.5">
            {metricOptions.map(opt => (
              <button
                key={opt.value}
                type="button"
                onClick={() => setMetric(opt.value)}
                className={`cursor-pointer rounded px-2.5 py-1 text-xs font-medium transition-colors ${
                  metric === opt.value
                    ? 'bg-background text-foreground shadow-xs'
                    : 'text-muted-foreground hover:text-foreground'
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>

          <div className="inline-flex rounded-md border border-border bg-panel p-0.5">
            {rangeOptions.map(opt => (
              <button
                key={opt.value}
                type="button"
                onClick={() => setRange(opt.value)}
                className={`cursor-pointer rounded px-2.5 py-1 text-xs font-medium transition-colors ${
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

      <div className="overflow-hidden rounded-lg border border-border bg-panel p-4">
        <div className="mb-3 flex min-h-6 flex-wrap items-center justify-between gap-2 text-xs text-muted-foreground">
          <div>
            {granularity !== 'day' && (
              <span className="inline-flex items-center rounded border border-border bg-background px-2 py-0.5 text-[11px] font-medium text-muted-foreground">
                {t(granularity === 'week' ? 'admin.chart_granularity_week' : 'admin.chart_granularity_month')}
              </span>
            )}
          </div>

          <div className="ml-auto">
            {hovered
              ? (
                  <span className="font-mono-tabular inline-flex flex-wrap items-center gap-2 rounded border border-border bg-background px-2.5 py-1 text-[11px] text-foreground">
                    <span className="font-medium">{formatBucketHoverLabel(hovered, granularity)}</span>
                    <span>{t('admin.chart_completions', { count: formatNumber(hovered.completions) })}</span>
                    <span>
                      {t('admin.token_breakdown', {
                        input: formatNumber(hovered.input_tokens),
                        output: formatNumber(hovered.output_tokens),
                        cached: formatNumber(hovered.cached_tokens),
                      })}
                    </span>
                    <span className="font-semibold">{formatCny(hovered.cost_cny)}</span>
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
        </div>

        {buckets.length > 0
          ? (
              <div>
                <div className={`flex h-28 w-full items-end pt-2 ${barGapClass}`}>
                  {buckets.map((bucket) => {
                    const val = metricValue(bucket, metric)
                    const heightPct = val > 0 && maxVal > 0 ? Math.max(8, Math.round((val / maxVal) * 100)) : 2
                    const isHovered = hoveredKey === bucket.key

                    return (
                      <div
                        key={bucket.key}
                        className="group flex h-full min-w-0 flex-1 items-end justify-center"
                        onMouseEnter={() => setHoveredKey(bucket.key)}
                        onMouseLeave={() => setHoveredKey(null)}
                      >
                        <div
                          className={`w-full max-w-7 rounded-t-xs transition-colors ${
                            val === 0
                              ? 'bg-subtle'
                              : isHovered
                                ? 'bg-primary'
                                : 'bg-primary/70 group-hover:bg-primary'
                          }`}
                          style={{ height: `${heightPct}%` }}
                        />
                      </div>
                    )
                  })}
                </div>

                <div
                  className={`font-mono-tabular mt-2 flex items-center gap-2 text-[10px] text-muted-foreground ${
                    axisTicks.length === 1 ? 'justify-center' : 'justify-between'
                  }`}
                >
                  {axisTicks.map(tick => (
                    <span key={tick.key} className="shrink-0 whitespace-nowrap">
                      {tick.label}
                    </span>
                  ))}
                </div>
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
