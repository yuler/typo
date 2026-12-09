import type { Locale } from '@/lib/i18n'
import { useEffect, useState } from 'react'
import { CliInstallBlock } from '@/components/CliInstallBlock'
import { PlatformIcon } from '@/components/PlatformIcons'
import { $t, getLocalizedPath } from '@/lib/i18n'
import { getAssetUrl, releases } from '@/lib/releases'
import { Link } from '@/lib/router'

type PlatformKey = 'macos' | 'windows' | 'linux'

interface DownloadAsset {
  name: string
  platform: PlatformKey
  label: string
  url: string
}

function getLatestVersion(): string {
  if (typeof __APP_VERSION__ === 'string' && __APP_VERSION__ && __APP_VERSION__ !== '0.0.0')
    return __APP_VERSION__
  return releases[0]?.version || '0.0.0'
}

function buildAssetsForVersion(version: string): Record<PlatformKey, DownloadAsset[]> {
  const fallbackRelease = releases[0]
  const matchingRelease = releases.find(r => r.version === version)

  if (matchingRelease) {
    const grouped: Record<PlatformKey, DownloadAsset[]> = { macos: [], windows: [], linux: [] }
    for (const asset of matchingRelease.assets) {
      const p = asset.platform as PlatformKey
      if (grouped[p]) {
        let label = asset.name
          .split('_')
          .pop()
          ?.replace('.msi', '')
          .replace('.exe', '')
          .replace('.dmg', '')
          .replace('.deb', '')
          .replace('.AppImage', '') || asset.name
        if (asset.name.endsWith('_macos.dmg'))
          label = 'macOS (Universal)'
        else if (asset.name.startsWith('typo-gui') && asset.name.endsWith('.deb'))
          label = 'Debian / Ubuntu (.deb)'
        else if (asset.name.startsWith('typo-gui') && asset.name.endsWith('.rpm'))
          label = 'Fedora / openSUSE (.rpm)'
        grouped[p].push({
          name: asset.name,
          platform: p,
          label,
          url: getAssetUrl(matchingRelease.version, asset.name),
        })
      }
    }
    return grouped
  }

  // Dynamic version from Git Tag newer than packages/releases/data/*.json
  if (version !== '0.0.0') {
    const mk = (platform: PlatformKey, label: string, name: string): DownloadAsset => ({
      platform,
      label,
      name,
      url: getAssetUrl(version, name),
    })
    return {
      macos: [
        mk('macos', 'macOS (Universal)', `typo_${version}_macos.dmg`),
      ],
      windows: [
        mk('windows', 'x64 Installer (.exe)', `typo_${version}_x64-setup.exe`),
      ],
      linux: [
        mk('linux', 'Debian / Ubuntu (.deb)', `typo-gui_${version}_amd64.deb`),
        mk('linux', 'Fedora / openSUSE (.rpm)', `typo-gui-${version}-1.x86_64.rpm`),
      ],
    }
  }

  if (fallbackRelease) {
    return buildAssetsForVersion(fallbackRelease.version)
  }

  const latestUrl = 'https://github.com/yuler/typo/releases/latest'
  return {
    macos: [{ platform: 'macos', label: 'macOS', name: 'GitHub Releases', url: latestUrl }],
    windows: [{ platform: 'windows', label: 'Windows', name: 'GitHub Releases', url: latestUrl }],
    linux: [{ platform: 'linux', label: 'Linux', name: 'GitHub Releases', url: latestUrl }],
  }
}

export function DownloadsPage({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const version = getLatestVersion()
  const assetsByPlatform = buildAssetsForVersion(version)
  const [detectedPlatform, setDetectedPlatform] = useState<PlatformKey | null>(null)

  useEffect(() => {
    const ua = window.navigator.userAgent.toLowerCase()
    if (ua.includes('win'))
      setDetectedPlatform('windows')
    else if (ua.includes('linux'))
      setDetectedPlatform('linux')
    else
      setDetectedPlatform('macos')
  }, [])

  const bestAsset = detectedPlatform
    ? assetsByPlatform[detectedPlatform].find(
      a =>
        (detectedPlatform === 'macos' && a.name.includes('_macos.dmg'))
        || (detectedPlatform === 'windows' && (a.name.endsWith('.exe') || a.name.endsWith('.msi')))
        || (detectedPlatform === 'linux' && a.name.endsWith('.deb')),
    ) || assetsByPlatform[detectedPlatform][0]
    : undefined

  const platformOrder: PlatformKey[] = ['macos', 'windows', 'linux']

  return (
    <main className="mx-auto max-w-5xl px-4 py-16 sm:px-6 sm:py-24">
      <div className="mx-auto max-w-3xl text-center">
        <p className="text-xs font-semibold uppercase tracking-[0.2em] text-zinc-500 dark:text-zinc-400">
          {tr('page.downloads.tag')}
        </p>
        <h1 className="mt-3 text-4xl font-bold tracking-tight text-zinc-900 sm:text-5xl dark:text-zinc-50">
          {tr('page.downloads.heading')}
        </h1>
        <p className="mt-4 text-pretty text-base text-zinc-600 sm:text-lg dark:text-zinc-400">
          {tr('page.downloads.p')}
        </p>
        {version !== '0.0.0' && (
          <div className="mt-6 inline-flex items-center gap-2 rounded-full border border-zinc-200 bg-white px-4 py-1.5 text-xs font-semibold text-zinc-700 shadow-xs dark:border-zinc-800 dark:bg-zinc-900 dark:text-zinc-300">
            <span>
              {tr('page.downloads.latest_version')}
              :
            </span>
            <span className="font-mono text-zinc-900 dark:text-zinc-50">
              v
              {version}
            </span>
          </div>
        )}
      </div>

      {/* Primary auto-detected download card */}
      <div className="mx-auto mt-12 max-w-2xl rounded-3xl border border-zinc-200 bg-white p-8 text-center shadow-sm dark:border-zinc-800 dark:bg-zinc-900/80 sm:p-10">
        <div className="mx-auto flex h-16 w-16 items-center justify-center text-zinc-900 dark:text-zinc-50">
          {detectedPlatform
            ? <PlatformIcon platform={detectedPlatform} className="h-14 w-14" />
            : <div className="h-12 w-12 animate-pulse rounded-2xl bg-zinc-200 dark:bg-zinc-800" />}
        </div>

        <p className="mt-4 text-sm font-medium text-zinc-500 dark:text-zinc-400">
          {detectedPlatform
            ? tr(`page.downloads.platform.${detectedPlatform}`)
            : tr('page.downloads.platform.detecting')}
        </p>

        {bestAsset && detectedPlatform && (
          <div className="mt-6 flex flex-col items-center gap-2">
            <a
              href={bestAsset.url}
              className="inline-flex items-center justify-center gap-2 rounded-2xl bg-zinc-900 px-8 py-3.5 text-sm font-semibold text-white shadow-md transition hover:bg-zinc-800 dark:bg-zinc-100 dark:text-zinc-900 dark:hover:bg-zinc-200"
            >
              {tr('page.downloads.download_button', {
                platform: tr(`page.downloads.platform.${detectedPlatform}`),
              })}
            </a>
            <span className="font-mono text-xs text-zinc-500 dark:text-zinc-400">
              {bestAsset.name}
            </span>
          </div>
        )}
      </div>

      {/* CLI quick install */}
      <section className="mx-auto mt-12 max-w-2xl rounded-3xl border border-zinc-200 bg-white p-6 shadow-sm dark:border-zinc-800 dark:bg-zinc-900/80 sm:p-8">
        <CliInstallBlock locale={locale} />
      </section>

      {/* All platforms */}
      <section className="mt-20">
        <h2 className="text-center text-2xl font-bold tracking-tight text-zinc-900 dark:text-zinc-50">
          {tr('page.downloads.other_platforms')}
        </h2>

        <div className="mt-10 grid grid-cols-1 gap-8 md:grid-cols-3">
          {platformOrder.map(platform => (
            <div key={platform} className="flex flex-col gap-4">
              <div className="flex items-center gap-3">
                <div className="flex h-11 w-11 items-center justify-center rounded-xl bg-zinc-100 text-zinc-600 dark:bg-zinc-800 dark:text-zinc-400">
                  <PlatformIcon platform={platform} className="h-6 w-6" />
                </div>
                <h3 className="text-lg font-bold text-zinc-900 dark:text-zinc-50">
                  {tr(`page.downloads.platform.${platform}`)}
                </h3>
              </div>

              <div className="flex flex-col gap-3">
                {assetsByPlatform[platform].map(asset => (
                  <a
                    key={asset.name}
                    href={asset.url}
                    className="group flex flex-col rounded-xl border border-zinc-200 bg-white p-4 transition-all hover:border-zinc-300 hover:bg-zinc-50 dark:border-zinc-800 dark:bg-zinc-800/80 dark:hover:border-zinc-700 dark:hover:bg-zinc-800"
                  >
                    <div className="flex items-center justify-between">
                      <span className="text-sm font-bold text-zinc-900 dark:text-zinc-100">
                        {asset.label}
                      </span>
                      <svg
                        viewBox="0 0 24 24"
                        fill="none"
                        stroke="currentColor"
                        strokeWidth="2.5"
                        className="h-4 w-4 shrink-0 text-zinc-300 transition-colors group-hover:text-zinc-900 dark:text-zinc-600 dark:group-hover:text-zinc-100"
                        aria-hidden="true"
                      >
                        <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4" />
                        <polyline points="7 10 12 15 17 10" />
                        <line x1="12" y1="15" x2="12" y2="3" />
                      </svg>
                    </div>
                    <span className="mt-1 truncate font-mono text-[11px] text-zinc-500" title={asset.name}>
                      {asset.name}
                    </span>
                  </a>
                ))}
              </div>
              {platform === 'linux' && (
                <p className="text-xs text-zinc-500 dark:text-zinc-400">
                  {tr('page.downloads.linux_requires_cli')}
                </p>
              )}
            </div>
          ))}
        </div>
      </section>

      <div className="mt-24 flex justify-center border-t border-zinc-200 pt-16 dark:border-zinc-800/60">
        <Link
          href={getLocalizedPath('/releases', locale)}
          className="flex items-center gap-2 rounded-2xl bg-zinc-900 px-6 py-3 text-sm font-bold text-white shadow-lg transition-all hover:scale-[1.02] hover:bg-zinc-800 active:scale-[0.98] dark:bg-zinc-100 dark:text-zinc-900 dark:hover:bg-zinc-200"
        >
          <span>{tr('footer.link.releases')}</span>
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="3" className="h-4 w-4" aria-hidden="true">
            <path d="M5 12h14M12 5l7 7-7 7" />
          </svg>
        </Link>
      </div>
    </main>
  )
}
