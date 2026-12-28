import type { Locale } from '@/lib/i18n'
import { bcp47Map } from '@/lib/i18n'

/** Mirrors core's `number_with_delimiter`. */
export function formatNumber(value: number): string {
  return Number(value || 0).toLocaleString('en-US')
}

/** Mirrors core's `format_cny` helper. */
export function formatCny(amount: number): string {
  const value = Number(amount || 0)
  if (value === 0)
    return '¥0.00'
  if (Math.abs(value) < 0.01)
    return `¥${value.toFixed(4)}`
  return `¥${value.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`
}

const UNITS: [Intl.RelativeTimeFormatUnit, number][] = [
  ['year', 365 * 24 * 3600],
  ['month', 30 * 24 * 3600],
  ['day', 24 * 3600],
  ['hour', 3600],
  ['minute', 60],
]

/** Localized "3 days ago", like core's `time_ago_in_words`. */
export function timeAgo(iso: string, locale: Locale, now = Date.now()): string {
  const seconds = Math.round((new Date(iso).getTime() - now) / 1000)
  const rtf = new Intl.RelativeTimeFormat(bcp47Map[locale], { numeric: 'auto' })
  for (const [unit, size] of UNITS) {
    if (Math.abs(seconds) >= size)
      return rtf.format(Math.round(seconds / size), unit)
  }
  return rtf.format(0, 'minute')
}
