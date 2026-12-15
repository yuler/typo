import type { IntroCopy, IntroLocale } from './strings'
import { createContext, useContext } from 'react'
import { getIntroCopy } from './strings'

export interface IntroAssets {
  logo?: string
  music?: string
  voice?: string
  sfx?: {
    click?: string
    whoosh?: string
    pop?: string
    typing?: string
  }
}

export interface IntroContextValue {
  locale: IntroLocale
  copy: IntroCopy
  assets?: IntroAssets
  muted: boolean
}

export const IntroContext = createContext<IntroContextValue>({
  locale: 'zh',
  copy: getIntroCopy('zh'),
  muted: false,
})

export function useIntro() {
  return useContext(IntroContext)
}
