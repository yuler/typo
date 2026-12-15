import type { Locale } from '@/lib/i18n'
import type { PlatformKey } from '@/lib/releases'
import { useEffect, useState } from 'react'
import { CliInstallBlock } from '@/components/CliInstallBlock'
import { PlatformIcon } from '@/components/PlatformIcons'
import { $t, getLocalizedPath } from '@/lib/i18n'
import { detectClientPlatform, getLatestVersion, LATEST_DESKTOP_ASSETS } from '@/lib/releases'
import { Link } from '@/lib/router'

type HubTab = 'desktop' | 'cli'

export function DownloadHub({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const version = getLatestVersion()
  const [activeTab, setActiveTab] = useState<HubTab>('desktop')
  const [detectedPlatform, setDetectedPlatform] = useState<PlatformKey>('macos')

  useEffect(() => {
    setDetectedPlatform(detectClientPlatform())
  }, [])

  const verBadge = version !== '0.0.0' ? `v${version}` : ''

  const cards: Array<{
    platform: PlatformKey
    name: string
    desc: string
    cta: string
    href: string
    external: boolean
  }> = [
    {
      platform: 'macos',
      name: tr('page.downloads.platform.macos'),
      desc: tr('download_hub.macos.desc'),
      cta: tr('download_hub.macos.cta'),
      href: LATEST_DESKTOP_ASSETS.macos[0].url,
      external: true,
    },
    {
      platform: 'linux',
      name: tr('page.downloads.platform.linux'),
      desc: tr('download_hub.linux.desc'),
      cta: tr('download_hub.linux.cta'),
      href: getLocalizedPath('/downloads', locale),
      external: false,
    },
    {
      platform: 'windows',
      name: tr('page.downloads.platform.windows'),
      desc: tr('download_hub.windows.desc'),
      cta: tr('download_hub.windows.cta'),
      href: LATEST_DESKTOP_ASSETS.windows[0].url,
      external: true,
    },
  ]

  return (
    <section id="download-hub" className="scroll-mt-16 border-b border-zinc-200/80 py-14 sm:py-20 dark:border-zinc-800/80">
      <div className="mx-auto max-w-6xl px-4 sm:px-6">
        <div className="text-center">
          <p className="text-xs font-bold uppercase tracking-[0.18em] text-zinc-500 dark:text-zinc-400">
            {tr('download_hub.tag')}
          </p>
          <h2 className="mt-2.5 text-2xl font-bold tracking-tight text-zinc-900 sm:text-3xl dark:text-zinc-50">
            {tr('download_hub.title')}
          </h2>
        </div>

        {/* Single-line segmented tab switcher (never wraps on mobile) */}
        <div className="mt-6 flex justify-center">
          <div
            role="tablist"
            aria-label={tr('download_hub.title')}
            className="inline-flex flex-nowrap items-center gap-1 rounded-xl border border-zinc-200 bg-zinc-100 p-1 dark:border-zinc-800 dark:bg-zinc-900"
          >
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === 'desktop'}
              onClick={() => setActiveTab('desktop')}
              className={`cursor-pointer whitespace-nowrap rounded-lg px-4 py-1.5 text-xs font-semibold transition sm:text-sm ${
                activeTab === 'desktop'
                  ? 'bg-white text-zinc-900 shadow-xs dark:bg-zinc-800 dark:text-zinc-50'
                  : 'text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
              }`}
            >
              {tr('download_hub.tab.desktop')}
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={activeTab === 'cli'}
              onClick={() => setActiveTab('cli')}
              className={`cursor-pointer whitespace-nowrap rounded-lg px-4 py-1.5 text-xs font-semibold transition sm:text-sm ${
                activeTab === 'cli'
                  ? 'bg-white text-zinc-900 shadow-xs dark:bg-zinc-800 dark:text-zinc-50'
                  : 'text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
              }`}
            >
              {tr('download_hub.tab.cli')}
            </button>
          </div>
        </div>

        {activeTab === 'desktop'
          ? (
              <div className="mt-8 grid grid-cols-1 gap-3 md:grid-cols-3 md:gap-4">
                {cards.map((card) => {
                  const isCurrent = card.platform === detectedPlatform
                  const versionLabel = isCurrent
                    ? (verBadge ? `${tr('download_hub.current')} · ${verBadge}` : tr('download_hub.current'))
                    : verBadge

                  const desktopBtnClass = isCurrent
                    ? 'inline-flex h-10 w-full items-center justify-center rounded-lg bg-zinc-900 px-4 text-xs font-semibold text-zinc-50 shadow-xs transition hover:bg-zinc-800 dark:bg-zinc-50 dark:text-zinc-950 dark:hover:bg-zinc-200'
                    : 'inline-flex h-10 w-full items-center justify-center rounded-lg border border-zinc-300 bg-white px-4 text-xs font-semibold text-zinc-900 transition hover:border-zinc-400 hover:bg-zinc-50 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100 dark:hover:border-zinc-600 dark:hover:bg-zinc-800'

                  const mobileBtnClass = 'inline-flex h-9 shrink-0 items-center justify-center rounded-lg border border-zinc-300 bg-white px-3 text-xs font-semibold text-zinc-900 transition hover:bg-zinc-50 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-100'

                  return (
                    <div
                      key={card.platform}
                      className={`flex flex-row items-center justify-between gap-3 rounded-2xl border bg-white p-4 transition md:flex-col md:items-stretch md:p-6 dark:bg-zinc-900 ${
                        isCurrent
                          ? 'border-zinc-200 md:border-zinc-900 md:ring-1 md:ring-zinc-900 dark:border-zinc-800 dark:md:border-zinc-100 dark:md:ring-zinc-100'
                          : 'border-zinc-200 hover:border-zinc-300 dark:border-zinc-800 dark:hover:border-zinc-700'
                      }`}
                    >
                      <div className="min-w-0 flex-1">
                        <div className="flex items-center justify-between gap-2">
                          <div className="flex items-center gap-2">
                            <PlatformIcon platform={card.platform} className="h-4 w-4 shrink-0 text-zinc-700 dark:text-zinc-300" />
                            <strong className="text-sm font-bold text-zinc-900 sm:text-base dark:text-zinc-50">
                              {card.name}
                            </strong>
                          </div>
                          {versionLabel && (
                            <span className="shrink-0 rounded-full border border-zinc-200 bg-zinc-50 px-2 py-0.5 font-mono text-[11px] text-zinc-500 dark:border-zinc-800 dark:bg-zinc-950 dark:text-zinc-400">
                              {versionLabel}
                            </span>
                          )}
                        </div>
                        <p className="mt-1.5 text-xs leading-relaxed text-zinc-500 sm:text-sm dark:text-zinc-400">
                          {card.desc}
                        </p>
                      </div>

                      {/* Desktop / iPad button */}
                      <div className="hidden md:block">
                        {card.external
                          ? (
                              <a href={card.href} className={desktopBtnClass}>
                                {card.cta}
                              </a>
                            )
                          : (
                              <Link href={card.href} className={desktopBtnClass}>
                                {card.cta}
                              </Link>
                            )}
                      </div>

                      {/* Mobile compact button */}
                      <div className="md:hidden">
                        <Link href={getLocalizedPath('/downloads', locale)} className={mobileBtnClass}>
                          {tr('download_hub.mobile_details')}
                        </Link>
                      </div>
                    </div>
                  )
                })}
              </div>
            )
          : (
              <div className="mx-auto mt-8 max-w-3xl rounded-2xl border border-zinc-200 bg-white p-5 shadow-xs sm:p-6 dark:border-zinc-800 dark:bg-zinc-900">
                <CliInstallBlock locale={locale} platform={detectedPlatform} />
              </div>
            )}

        {/* Footnote bar */}
        <div className="mt-5 flex flex-wrap items-center justify-between gap-2 rounded-xl border border-dashed border-zinc-300 bg-zinc-100/70 px-4 py-2.5 text-xs text-zinc-600 dark:border-zinc-800 dark:bg-zinc-900/60 dark:text-zinc-400">
          <span>
            {activeTab === 'desktop' ? tr('download_hub.foot.desktop') : tr('download_hub.foot.cli')}
          </span>
          <Link
            href={getLocalizedPath('/releases', locale)}
            className="shrink-0 font-semibold text-zinc-900 transition hover:underline dark:text-zinc-100"
          >
            {tr('download_hub.foot.releases')}
          </Link>
        </div>
      </div>
    </section>
  )
}
