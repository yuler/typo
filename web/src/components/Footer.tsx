import type { Locale } from '@/lib/i18n'
import { useEffect, useId, useRef, useState } from 'react'
import { BrandLogo } from '@/components/BrandLogo'
import { $t, getLocalizedPath, locales } from '@/lib/i18n'
import { getLatestVersion } from '@/lib/releases'
import { Link } from '@/lib/router'
import { useRouter } from '@/lib/router-context'

type LegalTopic = 'privacy' | 'terms' | 'security'

const GITHUB_URL = 'https://github.com/yuler/typo'
const ISSUES_URL = 'https://github.com/yuler/typo/issues'
const OMARCHY_URL = 'https://github.com/yuler/typo/tree/main/plugins/omarchy'

const SHORT_LOCALE_LABELS: Record<Locale, string> = {
  zh: '中文',
  en: 'EN',
  jp: '日本語',
}

export function Footer({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const { pathname } = useRouter()
  const year = new Date().getFullYear()
  const version = getLatestVersion()
  const [legalTopic, setLegalTopic] = useState<LegalTopic | null>(null)
  const dialogTitleId = useId()
  const closeBtnRef = useRef<HTMLButtonElement>(null)

  useEffect(() => {
    if (!legalTopic)
      return
    closeBtnRef.current?.focus()
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === 'Escape')
        setLegalTopic(null)
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [legalTopic])

  const linkClass = 'text-sm text-zinc-600 transition hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'

  return (
    <footer className="border-t border-zinc-200 bg-white dark:border-zinc-800 dark:bg-zinc-900/50">
      <div className="mx-auto max-w-6xl px-4 py-12 sm:px-6 lg:py-14">
        <div className="grid grid-cols-2 gap-8 lg:grid-cols-[1.5fr_1fr_1fr_1fr] lg:gap-10">
          {/* Col 1: Brand */}
          <div className="col-span-2 lg:col-span-1">
            <Link
              href={getLocalizedPath('/', locale)}
              className="inline-flex items-center transition-opacity hover:opacity-85"
              aria-label={tr('header.brand_aria')}
            >
              <BrandLogo className="h-5 w-auto" />
            </Link>
            <p className="mt-3 max-w-xs text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">
              {tr('footer.tagline')}
            </p>
            {version !== '0.0.0' && (
              <div className="mt-4 inline-flex items-center gap-2 text-xs text-zinc-500 dark:text-zinc-400">
                <span className="h-1.5 w-1.5 rounded-full bg-green-500 dark:bg-green-400" aria-hidden="true" />
                <span className="font-mono">{tr('footer.status', { version })}</span>
              </div>
            )}
          </div>

          {/* Col 2: Product */}
          <div>
            <h3 className="text-xs font-bold uppercase tracking-wider text-zinc-900 dark:text-zinc-100">
              {tr('footer.col.product')}
            </h3>
            <ul className="mt-3.5 space-y-2.5">
              <li>
                <Link href={getLocalizedPath('/downloads', locale)} className={linkClass}>
                  {tr('footer.link.downloads')}
                </Link>
              </li>
              <li>
                <Link href={getLocalizedPath('/releases', locale)} className={linkClass}>
                  {tr('footer.link.releases')}
                </Link>
              </li>
              <li>
                <Link href={getLocalizedPath('/downloads', locale)} className={linkClass}>
                  {tr('footer.link.cli')}
                </Link>
              </li>
              <li>
                <a href={OMARCHY_URL} target="_blank" rel="noreferrer" className={linkClass}>
                  {tr('footer.link.omarchy')}
                </a>
              </li>
            </ul>
          </div>

          {/* Col 3: Resources */}
          <div>
            <h3 className="text-xs font-bold uppercase tracking-wider text-zinc-900 dark:text-zinc-100">
              {tr('footer.col.resources')}
            </h3>
            <ul className="mt-3.5 space-y-2.5">
              <li>
                <Link href={getLocalizedPath('/docs/quickstart', locale)} className={linkClass}>
                  {tr('footer.link.docs')}
                </Link>
              </li>
              <li>
                <Link href={getLocalizedPath('/blog', locale)} className={linkClass}>
                  {tr('footer.link.blog')}
                </Link>
              </li>
              <li>
                <a href={GITHUB_URL} target="_blank" rel="noreferrer" className={`inline-flex items-center gap-1 ${linkClass}`}>
                  <span>{tr('footer.link.github')}</span>
                  <span aria-hidden="true" className="text-xs opacity-70">↗</span>
                </a>
              </li>
              <li>
                <a href={ISSUES_URL} target="_blank" rel="noreferrer" className={`inline-flex items-center gap-1 ${linkClass}`}>
                  <span>{tr('footer.link.issues')}</span>
                  <span aria-hidden="true" className="text-xs opacity-70">↗</span>
                </a>
              </li>
            </ul>
          </div>

          {/* Col 4: Legal */}
          <div>
            <h3 className="text-xs font-bold uppercase tracking-wider text-zinc-900 dark:text-zinc-100">
              {tr('footer.col.legal')}
            </h3>
            <ul className="mt-3.5 space-y-2.5">
              <li>
                <button type="button" onClick={() => setLegalTopic('privacy')} className={`cursor-pointer ${linkClass}`}>
                  {tr('footer.link.privacy')}
                </button>
              </li>
              <li>
                <button type="button" onClick={() => setLegalTopic('terms')} className={`cursor-pointer ${linkClass}`}>
                  {tr('footer.link.terms')}
                </button>
              </li>
              <li>
                <a href={GITHUB_URL} target="_blank" rel="noreferrer" className={linkClass}>
                  {tr('footer.link.license')}
                </a>
              </li>
              <li>
                <button type="button" onClick={() => setLegalTopic('security')} className={`cursor-pointer ${linkClass}`}>
                  {tr('footer.link.security')}
                </button>
              </li>
            </ul>
          </div>
        </div>

        <div className="mt-10 flex flex-wrap items-center justify-between gap-4 border-t border-zinc-200 pt-6 text-xs text-zinc-500 dark:border-zinc-800 dark:text-zinc-400">
          <p>{tr('footer.copyright', { year })}</p>
          <div className="flex items-center gap-3">
            <div className="inline-flex items-center gap-1.5">
              {locales.map((code, idx) => (
                <span key={code} className="inline-flex items-center gap-1.5">
                  {idx > 0 && <span aria-hidden="true" className="opacity-40">/</span>}
                  <Link
                    href={getLocalizedPath(pathname, code)}
                    className={code === locale
                      ? 'font-semibold text-zinc-900 dark:text-zinc-100'
                      : 'transition hover:text-zinc-900 dark:hover:text-zinc-100'}
                  >
                    {SHORT_LOCALE_LABELS[code]}
                  </Link>
                </span>
              ))}
            </div>
            <span aria-hidden="true" className="opacity-40">·</span>
            <span>
              ◐
              {tr('footer.theme_label')}
            </span>
          </div>
        </div>
      </div>

      {/* Legal Info Dialog */}
      {legalTopic && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" role="presentation">
          <button
            type="button"
            aria-label={tr('footer.legal.close')}
            onClick={() => setLegalTopic(null)}
            className="absolute inset-0 cursor-pointer bg-zinc-950/70 backdrop-blur-xs"
          />
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby={dialogTitleId}
            className="relative z-10 w-full max-w-lg rounded-2xl border border-zinc-200 bg-white p-6 shadow-2xl dark:border-zinc-800 dark:bg-zinc-900"
          >
            <div className="flex items-center justify-between gap-4">
              <h2 id={dialogTitleId} className="text-base font-bold text-zinc-900 dark:text-zinc-50">
                {tr(`footer.legal.${legalTopic}.title`)}
              </h2>
              <button
                ref={closeBtnRef}
                type="button"
                onClick={() => setLegalTopic(null)}
                aria-label={tr('footer.legal.close')}
                className="flex h-8 w-8 cursor-pointer items-center justify-center rounded-lg border border-zinc-200 text-zinc-500 transition hover:bg-zinc-100 hover:text-zinc-900 dark:border-zinc-800 dark:text-zinc-400 dark:hover:bg-zinc-800 dark:hover:text-zinc-50"
              >
                <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true">
                  <path d="M6 6l12 12M18 6L6 18" />
                </svg>
              </button>
            </div>
            <p className="mt-4 text-sm leading-relaxed text-zinc-600 dark:text-zinc-300">
              {tr(`footer.legal.${legalTopic}.body`)}
            </p>
            <div className="mt-6 flex justify-end">
              <button
                type="button"
                onClick={() => setLegalTopic(null)}
                className="cursor-pointer rounded-lg bg-zinc-900 px-4 py-2 text-xs font-semibold text-zinc-50 transition hover:bg-zinc-800 dark:bg-zinc-50 dark:text-zinc-950 dark:hover:bg-zinc-200"
              >
                {tr('footer.legal.close')}
              </button>
            </div>
          </div>
        </div>
      )}
    </footer>
  )
}
