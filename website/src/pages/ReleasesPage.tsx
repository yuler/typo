import type { Locale } from '@/lib/i18n'
import { PlatformIcon } from '@/components/PlatformIcons'
import { $t, formatDateLong } from '@/lib/i18n'
import { getAssetUrl, releases } from '@/lib/releases'

export function ReleasesPage({ locale }: { locale: Locale }) {
  const tr = $t(locale)

  return (
    <main className="mx-auto max-w-4xl px-4 py-16 sm:px-6 sm:py-20">
      <div className="mb-14">
        <h1 className="text-3xl font-bold tracking-tight text-zinc-900 sm:text-4xl dark:text-zinc-50">
          {tr('page.releases.heading')}
        </h1>
        <p className="mt-3 text-base text-zinc-600 dark:text-zinc-400">
          {tr('page.releases.p')}
        </p>
      </div>

      <div className="ml-2">
        {releases.map((release, index) => {
          const isLatest = index === 0
          const localizedNotes = release.notes_i18n?.[locale] || release.notes_i18n?.en
          const notes = localizedNotes?.length ? localizedNotes.join('\n') : release.notes
          const versionAnchorId = `v${release.version}`

          return (
            <div
              key={release.version}
              id={versionAnchorId}
              className="group relative scroll-mt-24 rounded-2xl px-4 pb-16 pl-10 pt-6 transition-all duration-300 [&:target]:bg-zinc-100 [&:target]:ring-1 [&:target]:ring-zinc-300/80 dark:[&:target]:bg-zinc-900/60 dark:[&:target]:ring-zinc-700"
            >
              <div
                className="absolute bottom-0 left-0 top-1 w-px bg-zinc-200 group-last:bg-transparent dark:bg-zinc-800"
                aria-hidden="true"
              >
                <div
                  className={`absolute inset-0 bg-gradient-to-b ${
                    isLatest ? 'from-zinc-400 dark:from-zinc-500' : 'from-zinc-200 dark:from-zinc-700'
                  } to-transparent`}
                />
              </div>

              <div
                className={`absolute left-[-5px] top-1.5 h-2.5 w-2.5 rounded-full border-2 border-white transition-all duration-300 group-hover:scale-125 group-hover:ring-4 dark:border-zinc-950 ${
                  isLatest
                    ? 'bg-zinc-900 ring-zinc-100 dark:bg-zinc-100 dark:ring-zinc-800/50'
                    : 'bg-zinc-300 group-hover:bg-zinc-900 group-hover:ring-zinc-100 dark:bg-zinc-600 dark:group-hover:bg-zinc-100 dark:group-hover:ring-zinc-800/50'
                }`}
                aria-hidden="true"
              />

              <div className="flex flex-col gap-2">
                <div className="flex flex-wrap items-center gap-x-4 gap-y-2">
                  <h2 className="flex items-center text-2xl font-bold leading-none tracking-tight text-zinc-900 dark:text-zinc-50">
                    v
                    {release.version}
                    {isLatest && (
                      <span className="ml-3 inline-flex items-center rounded-full bg-zinc-900 px-3 py-1 text-[10px] font-bold uppercase tracking-widest text-zinc-50 shadow-sm dark:bg-zinc-100 dark:text-zinc-900">
                        {tr('page.releases.latest')}
                      </span>
                    )}
                  </h2>
                  <time className="rounded-full border border-zinc-200/50 bg-zinc-100/80 px-3 py-1 text-xs font-medium text-zinc-500 dark:border-zinc-700/50 dark:bg-zinc-800/40 dark:text-zinc-400">
                    {formatDateLong(new Date(release.date), locale)}
                  </time>
                </div>

                <div className="prose prose-sm prose-zinc mt-2 max-w-none dark:prose-invert">
                  <p className="whitespace-pre-line text-base/relaxed text-zinc-600 dark:text-zinc-400">
                    {notes}
                  </p>
                </div>

                <div className="mt-6 flex flex-wrap gap-4">
                  {release.assets.map(asset => (
                    <a
                      key={asset.name}
                      href={getAssetUrl(release.version, asset.name)}
                      className="flex items-center gap-4 rounded-2xl border border-zinc-200 bg-white p-3 pr-4 text-sm font-medium text-zinc-900 shadow-sm transition-all hover:border-zinc-300 hover:bg-zinc-50 hover:shadow-md dark:border-zinc-800 dark:bg-zinc-900 dark:text-zinc-100 dark:hover:border-zinc-700 dark:hover:bg-zinc-800"
                    >
                      <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-zinc-100 text-zinc-600 dark:bg-zinc-800 dark:text-zinc-400">
                        <PlatformIcon platform={asset.platform} className="h-6 w-6" />
                      </div>
                      <div className="flex min-w-0 flex-col">
                        <span className="capitalize leading-tight">
                          {tr(`page.downloads.platform.${asset.platform as 'macos' | 'windows' | 'linux'}`)}
                        </span>
                        <span className="max-w-[120px] truncate text-[11px] font-normal text-zinc-500 sm:max-w-none" title={asset.name}>
                          {asset.name.split('_').pop()}
                        </span>
                      </div>
                      <svg
                        viewBox="0 0 24 24"
                        fill="none"
                        stroke="currentColor"
                        strokeWidth="2.5"
                        strokeLinecap="round"
                        strokeLinejoin="round"
                        className="ml-2 h-4 w-4 text-zinc-300 transition-colors group-hover:text-zinc-900 dark:text-zinc-600 dark:group-hover:text-zinc-200"
                        aria-hidden="true"
                      >
                        <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4" />
                        <polyline points="7 10 12 15 17 10" />
                        <line x1="12" y1="15" x2="12" y2="3" />
                      </svg>
                    </a>
                  ))}
                </div>
              </div>
            </div>
          )
        })}
      </div>
    </main>
  )
}
