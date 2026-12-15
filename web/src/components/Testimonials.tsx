import type { Locale } from '@/lib/i18n'
import { useEffect, useRef, useState } from 'react'
import gonghuiAvatar from '@/assets/testimonials/gonghui.png'
import jianwuAvatar from '@/assets/testimonials/jianwu.png'
import yulerAvatar from '@/assets/testimonials/yuler.png'
import { $t } from '@/lib/i18n'

const AUTO_ROTATE_MS = 6000

export function Testimonials({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const [activeIndex, setActiveIndex] = useState(0)
  const [paused, setPaused] = useState(false)
  const [mobileIndex, setMobileIndex] = useState(0)
  const scrollerRef = useRef<HTMLDivElement>(null)

  const items = [
    {
      quote: tr('testimonials.quote.yuler'),
      name: 'Yuler',
      role: tr('testimonials.role.creator'),
      image: yulerAvatar,
    },
    {
      quote: tr('testimonials.quote.jianwu'),
      name: 'JianWu',
      role: tr('testimonials.role.co_founder'),
      image: jianwuAvatar,
    },
    {
      quote: tr('testimonials.quote.gonghui'),
      name: 'GongHui',
      role: tr('testimonials.role.co_founder'),
      image: gonghuiAvatar,
    },
  ]

  useEffect(() => {
    if (paused)
      return
    if (typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches)
      return

    const id = window.setInterval(() => {
      setActiveIndex(prev => (prev + 1) % items.length)
    }, AUTO_ROTATE_MS)
    return () => window.clearInterval(id)
  }, [paused, items.length])

  function handleSelectAuthor(idx: number) {
    setActiveIndex(idx)
    setPaused(true)
  }

  function handleMobileScroll() {
    const el = scrollerRef.current
    if (!el)
      return
    const cardWidth = el.clientWidth * 0.84
    if (cardWidth <= 0)
      return
    const idx = Math.round(el.scrollLeft / cardWidth)
    setMobileIndex(Math.max(0, Math.min(items.length - 1, idx)))
  }

  function scrollToMobileCard(idx: number) {
    const el = scrollerRef.current
    if (!el)
      return
    const child = el.children[idx] as HTMLElement | undefined
    child?.scrollIntoView({ behavior: 'smooth', inline: 'center', block: 'nearest' })
    setMobileIndex(idx)
  }

  const active = items[activeIndex]

  return (
    <section className="py-14 sm:py-20" aria-label={tr('testimonials.title')}>
      <div className="mx-auto max-w-6xl px-4 sm:px-6">
        <div className="text-center">
          <p className="text-xs font-bold uppercase tracking-[0.18em] text-zinc-500 dark:text-zinc-400">
            {tr('testimonials.tag')}
          </p>
          <h2 className="mt-2.5 text-2xl font-bold tracking-tight text-zinc-900 sm:text-3xl dark:text-zinc-50">
            {tr('testimonials.title')}
          </h2>
        </div>

        {/* PC & iPad: Frameless Editorial Quote Spotlight + Author Switcher */}
        <div
          className="mx-auto mt-10 hidden max-w-3xl text-center md:block"
          onMouseEnter={() => setPaused(true)}
          onMouseLeave={() => setPaused(false)}
          onFocus={() => setPaused(true)}
          onBlur={() => setPaused(false)}
        >
          <div className="font-serif text-5xl leading-none text-zinc-300 select-none dark:text-zinc-700" aria-hidden="true">
            &ldquo;
          </div>
          <blockquote className="mt-3 min-h-[4.5rem] text-balance text-xl font-medium leading-relaxed tracking-tight text-zinc-900 lg:text-2xl dark:text-zinc-50">
            {active.quote}
          </blockquote>

          <div className="mt-8 flex flex-wrap items-center justify-center gap-3" role="tablist" aria-label={tr('testimonials.title')}>
            {items.map((item, idx) => {
              const isSelected = idx === activeIndex
              return (
                <button
                  key={item.name}
                  type="button"
                  role="tab"
                  aria-selected={isSelected}
                  aria-label={tr('testimonials.select_author', { name: item.name })}
                  onClick={() => handleSelectAuthor(idx)}
                  className={`inline-flex cursor-pointer items-center gap-2.5 rounded-full border py-1.5 pl-1.5 pr-4 text-left transition ${
                    isSelected
                      ? 'border-zinc-300 bg-white opacity-100 shadow-xs dark:border-zinc-700 dark:bg-zinc-900'
                      : 'border-transparent bg-transparent opacity-55 hover:opacity-85'
                  }`}
                >
                  <img
                    src={item.image}
                    alt={item.name}
                    width={32}
                    height={32}
                    decoding="async"
                    className="h-8 w-8 shrink-0 rounded-full object-cover ring-1 ring-zinc-200 dark:ring-zinc-700"
                  />
                  <div>
                    <div className="text-xs font-bold text-zinc-900 dark:text-zinc-50">{item.name}</div>
                    <div className="text-[11px] text-zinc-500 dark:text-zinc-400">{item.role}</div>
                  </div>
                </button>
              )
            })}
          </div>
        </div>

        {/* Mobile: Horizontal Snap Carousel + Pagination Dots */}
        <div className="mt-8 md:hidden">
          <div
            ref={scrollerRef}
            onScroll={handleMobileScroll}
            className="flex snap-x snap-mandatory gap-3 overflow-x-auto pb-2 no-scrollbar"
          >
            {items.map(item => (
              <article
                key={item.name}
                className="flex w-[84%] flex-none snap-center flex-col justify-between gap-4 rounded-2xl border border-zinc-200 bg-white p-5 shadow-xs dark:border-zinc-800 dark:bg-zinc-900"
              >
                <p className="text-sm leading-relaxed text-zinc-800 dark:text-zinc-200">
                  &ldquo;
                  {item.quote}
                  &rdquo;
                </p>
                <div className="flex items-center gap-2.5 border-t border-zinc-200/80 pt-3 dark:border-zinc-800">
                  <img
                    src={item.image}
                    alt={item.name}
                    width={32}
                    height={32}
                    decoding="async"
                    className="h-8 w-8 shrink-0 rounded-full object-cover ring-1 ring-zinc-200 dark:ring-zinc-700"
                  />
                  <div>
                    <div className="text-xs font-bold text-zinc-900 dark:text-zinc-50">{item.name}</div>
                    <div className="text-[11px] text-zinc-500 dark:text-zinc-400">{item.role}</div>
                  </div>
                </div>
              </article>
            ))}
          </div>

          <div className="mt-4 flex items-center justify-center gap-1.5">
            {items.map((item, idx) => (
              <button
                key={item.name}
                type="button"
                aria-label={tr('testimonials.select_author', { name: item.name })}
                onClick={() => scrollToMobileCard(idx)}
                className={`h-1.5 cursor-pointer rounded-full transition-all ${
                  mobileIndex === idx
                    ? 'w-5 bg-zinc-900 dark:bg-zinc-50'
                    : 'w-1.5 bg-zinc-300 dark:bg-zinc-700'
                }`}
              />
            ))}
          </div>
        </div>
      </div>
    </section>
  )
}
