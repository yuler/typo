import type { PlatformDailyUsage } from '@/lib/api'
import { describe, expect, it } from 'bun:test'
import { buildAxisTicks, buildUsageSeries, formatBucketHoverLabel } from './PlatformUsageChart'

function makeDay(date: string, tokens = 100, cost = 1.5, completions = 2): PlatformDailyUsage {
  return {
    date,
    completions,
    input_tokens: Math.floor(tokens * 0.6),
    output_tokens: Math.floor(tokens * 0.3),
    cached_tokens: Math.floor(tokens * 0.1),
    total_tokens: tokens,
    cost_cny: cost,
  }
}

describe('PlatformUsageChart series & axis helpers', () => {
  it('keeps daily granularity for 7d, 30d, and short all ranges (<= 60 days)', () => {
    const daily = [makeDay('2026-11-15', 500, 2, 3), makeDay('2026-12-30', 800, 4, 5)]

    const s7 = buildUsageSeries(daily, '7d', '2026-12-30')
    expect(s7.granularity).toBe('day')
    expect(s7.buckets).toHaveLength(7)
    expect(s7.buckets[0].startDate).toBe('2026-12-24')
    expect(s7.buckets[6].startDate).toBe('2026-12-30')

    const s30 = buildUsageSeries(daily, '30d', '2026-12-30')
    expect(s30.granularity).toBe('day')
    expect(s30.buckets).toHaveLength(30)

    const sAll = buildUsageSeries(daily, 'all', '2026-12-30')
    expect(sAll.granularity).toBe('day')
    expect(sAll.buckets).toHaveLength(46)
  })

  it('aggregates by calendar week (Mon-Sun, clamped at edges) for all ranges of 61-365 days', () => {
    // 2026-05-18 is Monday; 2026-12-30 is Wednesday (227 days)
    const daily = [
      makeDay('2026-05-18', 100, 1, 1),
      makeDay('2026-05-20', 200, 2, 2),
      makeDay('2026-12-29', 300, 3, 4),
      makeDay('2026-12-30', 400, 4, 5),
    ]

    const series = buildUsageSeries(daily, 'all', '2026-12-30')
    expect(series.granularity).toBe('week')
    expect(series.buckets).toHaveLength(33)

    const first = series.buckets[0]
    expect(first.key).toBe('2026-05-18')
    expect(first.startDate).toBe('2026-05-18')
    expect(first.endDate).toBe('2026-05-24')
    expect(first.total_tokens).toBe(300)
    expect(first.cost_cny).toBe(3)
    expect(first.completions).toBe(3)

    const last = series.buckets[series.buckets.length - 1]
    expect(last.key).toBe('2026-12-28')
    expect(last.startDate).toBe('2026-12-28')
    expect(last.endDate).toBe('2026-12-30')
    expect(last.total_tokens).toBe(700)
    expect(last.completions).toBe(9)
  })

  it('aggregates by calendar month for all ranges > 365 days', () => {
    const daily = [
      makeDay('2025-01-15', 100, 1, 1),
      makeDay('2025-01-20', 250, 2.5, 3),
      makeDay('2026-12-30', 500, 5, 6),
    ]

    const series = buildUsageSeries(daily, 'all', '2026-12-30')
    expect(series.granularity).toBe('month')
    expect(series.buckets).toHaveLength(24)

    expect(series.buckets[0].key).toBe('2025-01')
    expect(series.buckets[0].startDate).toBe('2025-01-15')
    expect(series.buckets[0].endDate).toBe('2025-01-31')
    expect(series.buckets[0].total_tokens).toBe(350)

    const last = series.buckets[series.buckets.length - 1]
    expect(last.key).toBe('2026-12')
    expect(last.startDate).toBe('2026-12-01')
    expect(last.endDate).toBe('2026-12-30')
    expect(last.total_tokens).toBe(500)
  })

  it('formats hover labels according to granularity and year boundary', () => {
    const dayBucket = buildUsageSeries([makeDay('2026-12-30')], '7d', '2026-12-30').buckets[6]
    expect(formatBucketHoverLabel(dayBucket, 'day')).toBe('2026-12-30')

    expect(formatBucketHoverLabel({ ...dayBucket, startDate: '2026-05-18', endDate: '2026-05-24' }, 'week'))
      .toBe('2026-05-18 ~ 05-24')

    expect(formatBucketHoverLabel({ ...dayBucket, startDate: '2025-12-29', endDate: '2026-01-04' }, 'week'))
      .toBe('2025-12-29 ~ 2026-01-04')

    expect(formatBucketHoverLabel({ ...dayBucket, startDate: '2026-12-28', endDate: '2026-12-28' }, 'week'))
      .toBe('2026-12-28')

    expect(formatBucketHoverLabel({ ...dayBucket, key: '2026-05' }, 'month'))
      .toBe('2026-05')
  })

  it('builds bounded, non-overflowing axis ticks across granularities', () => {
    const s7 = buildUsageSeries([makeDay('2026-12-30')], '7d', '2026-12-30')
    const ticks7 = buildAxisTicks(s7.buckets, s7.granularity)
    expect(ticks7).toHaveLength(7)
    expect(ticks7[0].label).toBe('12-24')
    expect(ticks7[6].label).toBe('12-30')

    const sWeek = buildUsageSeries([makeDay('2026-05-18'), makeDay('2026-12-30')], 'all', '2026-12-30')
    const ticksWeek = buildAxisTicks(sWeek.buckets, sWeek.granularity)
    expect(ticksWeek).toHaveLength(6)
    expect(ticksWeek[0].label).toBe('05-18')
    expect(ticksWeek[ticksWeek.length - 1].label).toBe('12-30')

    const sCrossYearWeek = buildUsageSeries([makeDay('2025-10-01'), makeDay('2026-03-01')], 'all', '2026-03-01')
    const ticksCrossYear = buildAxisTicks(sCrossYearWeek.buckets, sCrossYearWeek.granularity)
    expect(ticksCrossYear[0].label).toBe('25-10-01')
    expect(ticksCrossYear[ticksCrossYear.length - 1].label).toBe('26-03-01')

    const sMonth = buildUsageSeries([makeDay('2025-01-15'), makeDay('2026-12-30')], 'all', '2026-12-30')
    const ticksMonth = buildAxisTicks(sMonth.buckets, sMonth.granularity)
    expect(ticksMonth).toHaveLength(6)
    expect(ticksMonth[0].label).toBe('2025-01')
    expect(ticksMonth[ticksMonth.length - 1].label).toBe('2026-12')
  })
})
