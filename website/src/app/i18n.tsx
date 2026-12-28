import type { ReactNode } from 'react'
import type { Locale, WebMessageKey } from '@/lib/i18n'
import { createGenericTranslator, messages as sharedMessages } from '@typo/languages'
import { createContext, use, useCallback, useEffect, useMemo, useState } from 'react'
import { bcp47Map, detectLocale, saveLocalePreference } from '@/lib/i18n'
import appEn from '@/locales/app/en.json'
import appJp from '@/locales/app/jp.json'
import appZh from '@/locales/app/zh.json'
import en from '@/locales/en.json'
import jp from '@/locales/jp.json'
import zh from '@/locales/zh.json'

const appMessages = {
  en: { ...sharedMessages.en, ...en, ...appEn },
  zh: { ...sharedMessages.zh, ...zh, ...appZh },
  jp: { ...sharedMessages.jp, ...jp, ...appJp },
}

export type AppMessageKey = WebMessageKey | keyof typeof appEn
export type Translate = (key: AppMessageKey, vars?: Record<string, string | number | undefined | null>) => string

interface LocaleContextValue {
  locale: Locale
  setLocale: (locale: Locale) => void
  t: Translate
}

function translator(locale: Locale): Translate {
  return createGenericTranslator<AppMessageKey>(locale, appMessages as Record<Locale, Record<AppMessageKey, string>>)
}

const LocaleContext = createContext<LocaleContextValue>({
  locale: 'en',
  setLocale: () => {},
  t: translator('en'),
})

export function LocaleProvider({ children }: { children: ReactNode }) {
  const [locale, setLocaleState] = useState<Locale>(detectLocale)

  useEffect(() => {
    document.documentElement.lang = bcp47Map[locale]
  }, [locale])

  const setLocale = useCallback((next: Locale) => {
    saveLocalePreference(next)
    setLocaleState(next)
  }, [])

  const value = useMemo(() => ({ locale, setLocale, t: translator(locale) }), [locale, setLocale])
  return <LocaleContext value={value}>{children}</LocaleContext>
}

export function useLocale() {
  return use(LocaleContext)
}

export function useT() {
  return use(LocaleContext).t
}
