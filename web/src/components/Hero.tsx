import type { Locale } from '@/lib/i18n'
import type { PlatformKey } from '@/lib/releases'
import { lazy, Suspense, useEffect, useId, useRef, useState } from 'react'
import { PlatformIcon } from '@/components/PlatformIcons'
import { $t, getLocalizedPath } from '@/lib/i18n'
import { detectClientPlatform, getLatestVersion, LATEST_DESKTOP_ASSETS } from '@/lib/releases'
import { Link } from '@/lib/router'

const IntroPlayer = lazy(() => import('@/components/IntroPlayer'))

const PARTICLES = [
  { left: '12%', top: '18%', size: 3, dx: '12px', dy: '-14px', dur: '11s', del: '0s' },
  { left: '24%', top: '38%', size: 2, dx: '-10px', dy: '-18px', dur: '14s', del: '-3s' },
  { left: '38%', top: '14%', size: 2.5, dx: '16px', dy: '10px', dur: '13s', del: '-5s' },
  { left: '62%', top: '16%', size: 3, dx: '-14px', dy: '-12px', dur: '12s', del: '-2s' },
  { left: '78%', top: '28%', size: 2, dx: '10px', dy: '-16px', dur: '15s', del: '-7s' },
  { left: '86%', top: '14%', size: 2.5, dx: '-12px', dy: '14px', dur: '10s', del: '-4s' },
  { left: '48%', top: '44%', size: 2, dx: '8px', dy: '-10px', dur: '16s', del: '-6s' },
  { left: '18%', top: '62%', size: 2, dx: '14px', dy: '-12px', dur: '13s', del: '-1s' },
  { left: '82%', top: '58%', size: 2.5, dx: '-14px', dy: '-10px', dur: '11s', del: '-8s' },
] as const

export function Hero({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const version = getLatestVersion()
  const modalTitleId = useId()
  const closeBtnRef = useRef<HTMLButtonElement>(null)

  const [mounted, setMounted] = useState(false)
  const [detectedPlatform, setDetectedPlatform] = useState<PlatformKey | null>(null)
  const [userPaused, setUserPaused] = useState(false)
  const [theaterOpen, setTheaterOpen] = useState(false)

  useEffect(() => {
    setMounted(true)
    setDetectedPlatform(detectClientPlatform())
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches)
      setUserPaused(true)
  }, [])

  useEffect(() => {
    if (!theaterOpen)
      return
    const prevOverflow = document.body.style.overflow
    document.body.style.overflow = 'hidden'
    closeBtnRef.current?.focus()

    function onKeyDown(event: KeyboardEvent) {
      if (event.key === 'Escape')
        setTheaterOpen(false)
    }
    window.addEventListener('keydown', onKeyDown)
    return () => {
      document.body.style.overflow = prevOverflow
      window.removeEventListener('keydown', onKeyDown)
    }
  }, [theaterOpen])

  const primaryPlatform = detectedPlatform ?? 'macos'
  const primaryAsset = LATEST_DESKTOP_ASSETS[primaryPlatform][0]
  const stagePaused = userPaused || theaterOpen

  const badgeText = version !== '0.0.0'
    ? tr('hero.badge', { version })
    : tr('hero.badge_no_ver')

  return (
    <section className="relative overflow-hidden border-b border-zinc-200/80 pb-14 pt-10 sm:pb-20 sm:pt-14 dark:border-zinc-800/80">
      {/* Ambient Zinc Particle Nebula + Breathing Grid Glow */}
      <div className="pointer-events-none absolute inset-0 overflow-hidden" aria-hidden="true">
        <div className="hero-ambient-grid absolute inset-0" />
        <div className="hero-ambient-glow absolute -top-28 left-1/2 h-80 w-[min(44rem,95vw)] -translate-x-1/2 rounded-full" />
        {PARTICLES.map((p, idx) => (
          <span
            key={idx}
            className="hero-particle absolute rounded-full"
            style={{
              left: p.left,
              top: p.top,
              width: `${p.size}px`,
              height: `${p.size}px`,
              ['--dx' as string]: p.dx,
              ['--dy' as string]: p.dy,
              ['--dur' as string]: p.dur,
              ['--del' as string]: p.del,
            }}
          />
        ))}
      </div>

      <div className="relative mx-auto max-w-6xl px-4 sm:px-6">
        <div className="mx-auto flex max-w-3xl flex-col items-center text-center">
          <div className="inline-flex items-center gap-2 rounded-full border border-zinc-300/90 bg-zinc-900/[0.03] px-3 py-1 text-xs font-medium text-zinc-600 dark:border-zinc-700/90 dark:bg-zinc-50/[0.05] dark:text-zinc-300">
            <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-green-500 dark:bg-green-400" aria-hidden="true" />
            <span>{badgeText}</span>
          </div>

          <h1 className="mt-6 text-balance text-3xl font-extrabold tracking-tight text-zinc-900 sm:text-5xl lg:text-[3.5rem] lg:leading-[1.08] dark:text-zinc-50">
            {tr('hero.title')}
          </h1>

          <p className="mt-4 max-w-xl text-pretty text-base leading-relaxed text-zinc-600 sm:text-lg dark:text-zinc-400">
            {tr('hero.description')}
          </p>

          {/* Desktop & iPad CTA */}
          <div className="mt-7 hidden flex-wrap items-center justify-center gap-3 sm:flex">
            {primaryPlatform === 'linux'
              ? (
                  <Link
                    href={getLocalizedPath('/downloads', locale)}
                    className="inline-flex h-11 items-center justify-center gap-2 rounded-lg bg-zinc-900 px-5 text-sm font-semibold text-zinc-50 shadow-sm transition hover:scale-[1.02] hover:bg-zinc-800 active:scale-[0.98] dark:bg-zinc-50 dark:text-zinc-950 dark:hover:bg-zinc-200"
                  >
                    <PlatformIcon platform="linux" className="h-4 w-4" />
                    <span>
                      {tr('page.downloads.download_button', {
                        platform: tr('page.downloads.platform.linux'),
                      })}
                    </span>
                  </Link>
                )
              : (
                  <a
                    href={primaryAsset.url}
                    className="inline-flex h-11 items-center justify-center gap-2 rounded-lg bg-zinc-900 px-5 text-sm font-semibold text-zinc-50 shadow-sm transition hover:scale-[1.02] hover:bg-zinc-800 active:scale-[0.98] dark:bg-zinc-50 dark:text-zinc-950 dark:hover:bg-zinc-200"
                  >
                    <PlatformIcon platform={primaryPlatform} className="h-4 w-4" />
                    <span>
                      {tr('page.downloads.download_button', {
                        platform: tr(`page.downloads.platform.${primaryPlatform}`),
                      })}
                    </span>
                  </a>
                )}

            <button
              type="button"
              onClick={() => setTheaterOpen(true)}
              className="inline-flex h-11 cursor-pointer items-center justify-center gap-2 rounded-lg border border-zinc-300 bg-white px-5 text-sm font-semibold text-zinc-900 shadow-xs transition hover:scale-[1.02] hover:border-zinc-400 hover:bg-zinc-50 active:scale-[0.98] dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-50 dark:hover:border-zinc-600 dark:hover:bg-zinc-800"
            >
              <svg viewBox="0 0 24 24" width="14" height="14" fill="currentColor" aria-hidden="true">
                <path d="M8 5.14v13.72a1 1 0 0 0 1.52.85l10.92-6.86a1 1 0 0 0 0-1.7L9.52 4.29A1 1 0 0 0 8 5.14z" />
              </svg>
              <span>{tr('hero.watch')}</span>
            </button>
          </div>

          {/* Mobile CTA */}
          <div className="mt-6 flex w-full max-w-sm flex-col gap-2.5 sm:hidden">
            <a
              href="#download-hub"
              className="inline-flex h-11 w-full items-center justify-center rounded-lg bg-zinc-900 px-4 text-sm font-semibold text-zinc-50 shadow-sm transition active:scale-[0.98] dark:bg-zinc-50 dark:text-zinc-950"
            >
              {tr('hero.mobile_cta')}
            </a>
            <button
              type="button"
              onClick={() => setTheaterOpen(true)}
              className="inline-flex h-11 w-full cursor-pointer items-center justify-center gap-2 rounded-lg border border-zinc-300 bg-white px-4 text-sm font-semibold text-zinc-900 shadow-xs transition active:scale-[0.98] dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-50"
            >
              <svg viewBox="0 0 24 24" width="14" height="14" fill="currentColor" aria-hidden="true">
                <path d="M8 5.14v13.72a1 1 0 0 0 1.52.85l10.92-6.86a1 1 0 0 0 0-1.7L9.52 4.29A1 1 0 0 0 8 5.14z" />
              </svg>
              <span>{tr('hero.watch')}</span>
            </button>
          </div>
        </div>

        {/* Wide Remotion Demo Video Stage */}
        <div className="mx-auto mt-10 max-w-5xl sm:mt-12">
          <div className="group relative aspect-video w-full overflow-hidden rounded-2xl border border-zinc-300/90 bg-zinc-950 shadow-2xl dark:border-zinc-700/90">
            <div className="pointer-events-none size-full">
              {mounted
                ? (
                    <Suspense
                      fallback={(
                        <img
                          src="/intro-poster.jpg"
                          alt=""
                          className="size-full object-cover"
                        />
                      )}
                    >
                      <IntroPlayer locale={locale} mode="preview" paused={stagePaused} />
                    </Suspense>
                  )
                : (
                    <img
                      src="/intro-poster.jpg"
                      alt=""
                      className="size-full object-cover"
                    />
                  )}
            </div>

            {/* Clickable canvas overlay to open audible theater modal */}
            <button
              type="button"
              onClick={() => setTheaterOpen(true)}
              aria-label={tr('hero.stage.open_theater')}
              className="absolute inset-0 z-10 cursor-pointer bg-transparent transition group-hover:bg-black/5 focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-zinc-400"
            />

            {/* Bottom HUD */}
            <div className="pointer-events-none absolute inset-x-3 bottom-3 z-20 flex items-center justify-between gap-2 sm:inset-x-4 sm:bottom-4">
              <span className="inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-zinc-950/75 px-3 py-1 text-[11px] font-medium text-zinc-200 backdrop-blur-md">
                <span
                  className={`h-1.5 w-1.5 rounded-full ${stagePaused ? 'bg-zinc-400' : 'animate-pulse bg-green-400'}`}
                  aria-hidden="true"
                />
                <span>{stagePaused ? tr('hero.stage.paused') : tr('hero.stage.looping')}</span>
              </span>

              <button
                type="button"
                onClick={(event) => {
                  event.stopPropagation()
                  setUserPaused(prev => !prev)
                }}
                aria-pressed={userPaused}
                className="pointer-events-auto inline-flex cursor-pointer items-center gap-1.5 rounded-full border border-white/20 bg-zinc-950/80 px-3 py-1.5 text-xs font-semibold text-zinc-50 backdrop-blur-md transition hover:bg-zinc-900"
              >
                {userPaused
                  ? (
                      <>
                        <svg viewBox="0 0 24 24" width="12" height="12" fill="currentColor" aria-hidden="true">
                          <path d="M8 5.14v13.72a1 1 0 0 0 1.52.85l10.92-6.86a1 1 0 0 0 0-1.7L9.52 4.29A1 1 0 0 0 8 5.14z" />
                        </svg>
                        <span>{tr('hero.stage.resume')}</span>
                      </>
                    )
                  : (
                      <>
                        <svg viewBox="0 0 24 24" width="12" height="12" fill="currentColor" aria-hidden="true">
                          <rect x="6" y="4" width="4" height="16" rx="1" />
                          <rect x="14" y="4" width="4" height="16" rx="1" />
                        </svg>
                        <span>{tr('hero.stage.pause')}</span>
                      </>
                    )}
              </button>
            </div>
          </div>
        </div>
      </div>

      {/* Audible Remotion Theater Modal */}
      {theaterOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-3 sm:p-6" role="presentation">
          <button
            type="button"
            aria-label={tr('hero.modal.close')}
            onClick={() => setTheaterOpen(false)}
            className="absolute inset-0 cursor-pointer bg-zinc-950/80 backdrop-blur-sm"
          />
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby={modalTitleId}
            className="relative z-10 w-full max-w-5xl overflow-hidden rounded-2xl border border-zinc-700 bg-zinc-950 shadow-2xl"
          >
            <div className="flex items-center justify-between border-b border-zinc-800 px-4 py-3 text-zinc-100">
              <h2 id={modalTitleId} className="text-sm font-semibold">
                {tr('hero.modal.title')}
              </h2>
              <button
                ref={closeBtnRef}
                type="button"
                onClick={() => setTheaterOpen(false)}
                aria-label={tr('hero.modal.close')}
                className="flex h-8 w-8 cursor-pointer items-center justify-center rounded-lg border border-zinc-800 bg-zinc-900 text-zinc-300 transition hover:bg-zinc-800 hover:text-zinc-50"
              >
                <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true">
                  <path d="M6 6l12 12M18 6L6 18" />
                </svg>
              </button>
            </div>
            <div className="aspect-video w-full bg-black">
              <Suspense
                fallback={(
                  <div className="flex size-full items-center justify-center text-sm text-zinc-400">
                    {tr('hero.stage.loading')}
                  </div>
                )}
              >
                <IntroPlayer locale={locale} mode="theater" />
              </Suspense>
            </div>
          </div>
        </div>
      )}
    </section>
  )
}
