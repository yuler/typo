import type { Locale } from '@typo/languages'
import { createGenericTranslator, defaultLocale, localeFlags, localeNames, locales, messages as sharedMessages } from '@typo/languages'
import en from '@/locales/en.json'
import jp from '@/locales/jp.json'
import zh from '@/locales/zh.json'

export { defaultLocale, localeFlags, localeNames, locales }
export type { Locale }

export const bcp47Map: Record<Locale, string> = {
  en: 'en-US',
  zh: 'zh-CN',
  jp: 'ja-JP',
}

const mergedMessages = {
  en: { ...sharedMessages.en, ...en },
  zh: { ...sharedMessages.zh, ...zh },
  jp: { ...sharedMessages.jp, ...jp },
}

export type WebMessageKey = keyof typeof mergedMessages.en

const localeMap: Record<string, Locale> = {
  en: 'en',
  zh: 'zh',
  jp: 'jp',
  ja: 'jp',
}

export function getLocale(currentLocale?: string): Locale {
  return localeMap[currentLocale || ''] || defaultLocale
}

export function $t(currentLocale?: string) {
  return createGenericTranslator<WebMessageKey>(getLocale(currentLocale), mergedMessages as Record<Locale, Record<WebMessageKey, string>>)
}

export function getLocalizedPath(path: string, locale: Locale): string {
  if (
    path.startsWith('http://')
    || path.startsWith('https://')
    || path.startsWith('//')
    || path.startsWith('#')
    || path.startsWith('mailto:')
    || path.startsWith('tel:')
  ) {
    return path
  }

  const [pathWithoutHash, hash] = path.split('#')
  const segments = pathWithoutHash.split('/').filter(Boolean)
  const isLocale = ([...locales, 'ja'] as string[]).includes(segments[0] || '')
  const cleanSegments = isLocale ? segments.slice(1) : segments
  const cleanPath = cleanSegments.length ? `/${cleanSegments.join('/')}` : '/'

  const localized = locale === defaultLocale
    ? cleanPath
    : cleanPath === '/'
      ? `/${locale}`
      : `/${locale}${cleanPath}`

  return hash ? `${localized}#${hash}` : localized
}

export function extractLocaleFromPath(pathname: string): { locale: Locale, routePath: string } {
  const segments = pathname.split('/').filter(Boolean)
  const first = segments[0]
  if (first && (first === 'zh' || first === 'jp' || first === 'ja')) {
    const locale = getLocale(first)
    const rest = segments.slice(1)
    return {
      locale,
      routePath: rest.length ? `/${rest.join('/')}` : '/',
    }
  }
  return {
    locale: defaultLocale,
    routePath: segments.length ? `/${segments.join('/')}` : '/',
  }
}

export function formatDateLong(date: Date, locale: Locale) {
  return date.toLocaleDateString(bcp47Map[locale] || bcp47Map.en, {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
  })
}
