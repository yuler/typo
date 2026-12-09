import type { Locale } from '@/lib/i18n'
import type { PlatformKey } from '@/lib/releases'
import { useEffect, useRef, useState } from 'react'
import { CliInstallBlock } from '@/components/CliInstallBlock'
import { PlatformIcon } from '@/components/PlatformIcons'
import { $t, getLocalizedPath } from '@/lib/i18n'
import { detectClientPlatform, LATEST_DESKTOP_ASSETS } from '@/lib/releases'
import { Link } from '@/lib/router'

export function Hero({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const dialogRef = useRef<HTMLDialogElement>(null)
  const videoRef = useRef<HTMLVideoElement>(null)
  const [detectedPlatform, setDetectedPlatform] = useState<PlatformKey | null>(null)

  useEffect(() => {
    setDetectedPlatform(detectClientPlatform())
  }, [])

  const primaryAsset = detectedPlatform ? LATEST_DESKTOP_ASSETS[detectedPlatform][0] : undefined

  function openIntro() {
    dialogRef.current?.showModal()
    void videoRef.current?.play()
  }

  function closeIntro() {
    videoRef.current?.pause()
  }

  return (
    <section className="pb-10 pt-8 sm:pb-16 sm:pt-10">
      <div className="mx-auto max-w-5xl px-4 sm:px-6">
        <div className="flex flex-col items-center gap-8 text-center sm:gap-10">
          <div className="inline-flex items-center gap-2 rounded-full border border-yellow-200 bg-yellow-50/70 px-3 py-1 text-xs font-medium text-yellow-700 dark:border-yellow-700/50 dark:bg-yellow-900/20 dark:text-yellow-200">
            <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-yellow-400 dark:bg-yellow-300" aria-hidden="true" />
            {tr('hero.badge')}
          </div>
          <div className="space-y-4">
            <h1 className="text-balance text-4xl font-bold tracking-tight text-zinc-900 sm:text-5xl dark:text-zinc-50">
              {tr('hero.title')}
            </h1>
            <p className="mx-auto max-w-2xl text-pretty text-lg text-zinc-600 dark:text-zinc-400">
              {tr('hero.description')}
            </p>
          </div>
        </div>
      </div>

      <div className="relative mt-10 w-full sm:mt-12 lg:mt-14">
        <div className="mx-auto w-full max-w-6xl px-4 sm:px-6 lg:max-w-352 lg:px-8 xl:px-10">
          <button
            type="button"
            onClick={openIntro}
            aria-label={tr('hero.watch')}
            className="group relative mx-auto block aspect-video w-full max-w-5xl cursor-pointer overflow-hidden rounded-2xl bg-black shadow-2xl"
          >
            <img
              src="/intro-poster.jpg"
              alt=""
              className="size-full object-cover transition duration-300 group-hover:scale-[1.02] group-hover:opacity-90"
            />
            <span className="absolute inset-0 flex items-center justify-center">
              <span className="flex size-20 items-center justify-center rounded-full bg-white/90 text-zinc-900 shadow-xl ring-8 ring-white/20 backdrop-blur transition duration-300 group-hover:scale-110 group-hover:bg-white sm:size-24">
                <svg className="ml-1 size-9 sm:size-10" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
                  <path d="M8 5.14v13.72a1 1 0 0 0 1.52.85l10.92-6.86a1 1 0 0 0 0-1.7L9.52 4.29A1 1 0 0 0 8 5.14z" />
                </svg>
              </span>
            </span>
          </button>
        </div>
      </div>

      <div className="mx-auto mt-8 flex max-w-5xl flex-col items-center gap-6 px-4 sm:mt-10 sm:px-6">
        <div className="flex flex-wrap items-center justify-center gap-3">
          {primaryAsset && detectedPlatform
            ? (
                <a
                  href={primaryAsset.url}
                  className="inline-flex h-10 items-center justify-center gap-2 rounded-lg bg-zinc-900 px-5 text-sm font-semibold text-white shadow-sm transition hover:bg-zinc-800 dark:bg-zinc-100 dark:text-zinc-900 dark:hover:bg-zinc-200"
                >
                  <PlatformIcon platform={detectedPlatform} className="h-4 w-4" />
                  <span>
                    {tr('page.downloads.download_button', {
                      platform: tr(`page.downloads.platform.${detectedPlatform}`),
                    })}
                  </span>
                </a>
              )
            : (
                <Link
                  href={getLocalizedPath('/downloads', locale)}
                  className="inline-flex h-10 items-center justify-center rounded-lg bg-zinc-900 px-5 text-sm font-semibold text-white shadow-sm transition hover:bg-zinc-800 dark:bg-zinc-100 dark:text-zinc-900 dark:hover:bg-zinc-200"
                >
                  {tr('demo.download_free')}
                </Link>
              )}
          <Link
            href={getLocalizedPath('/downloads', locale)}
            className="inline-flex h-10 items-center justify-center rounded-lg border border-zinc-200 bg-white px-4 text-sm font-medium text-zinc-700 shadow-xs transition hover:border-zinc-300 hover:bg-zinc-50 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-200 dark:hover:border-zinc-600 dark:hover:bg-zinc-800"
          >
            {tr('page.downloads.other_platforms')}
          </Link>
        </div>

        <CliInstallBlock locale={locale} compact platform={detectedPlatform} />
      </div>

      <dialog
        ref={dialogRef}
        onClick={(event) => {
          if (event.target === dialogRef.current)
            dialogRef.current.close()
        }}
        onClose={closeIntro}
        className="m-auto max-h-[90vh] max-w-[90vw] overflow-visible rounded-2xl border-none bg-transparent p-0 shadow-2xl outline-none backdrop:bg-black/70"
      >
        <video
          ref={videoRef}
          src="/intro.mp4"
          poster="/intro-poster.jpg"
          className="block max-h-[85vh] w-[90vw] max-w-7xl rounded-2xl bg-black"
          controls
          playsInline
          preload="none"
        >
          {tr('hero.video_fallback')}
        </video>
      </dialog>
    </section>
  )
}
