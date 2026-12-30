import type { Locale } from '@/lib/i18n'
import { useEffect, useState } from 'react'
import { BrandLogo } from '@/components/BrandLogo'
import { LanguageDropdown } from '@/components/LanguageDropdown'
import { ThemeToggle } from '@/components/ThemeToggle'
import { useMarketingAuth } from '@/lib/auth-cache'
import { $t, getLocalizedPath, localeFlags, localeNames, locales } from '@/lib/i18n'
import { Link } from '@/lib/router'
import { useRouter } from '@/lib/router-context'

const GITHUB_URL = 'https://github.com/yuler/typo'

export function Header({ locale }: { locale: Locale }) {
  const { pathname } = useRouter()
  const tr = $t(locale)
  const [menuOpen, setMenuOpen] = useState(false)
  const auth = useMarketingAuth()

  useEffect(() => {
    setMenuOpen(false)
  }, [pathname])

  useEffect(() => {
    if (!menuOpen)
      return
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === 'Escape')
        setMenuOpen(false)
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [menuOpen])

  function makeLink(href: string, label: string) {
    const lPath = getLocalizedPath(href, locale)
    const active = pathname === lPath || (lPath !== '/' && pathname.startsWith(`${lPath}/`))
    return { href: lPath, label, active }
  }

  const nav = [
    makeLink('/docs', tr('header.nav.docs')),
    makeLink('/blog', tr('header.nav.blog')),
    makeLink('/downloads', tr('header.nav.downloads')),
  ]

  const languageItems = locales.map(code => ({
    code,
    name: localeNames[code],
    flag: localeFlags[code],
    href: getLocalizedPath(pathname, code),
    active: code === locale,
  }))

  return (
    <header className="sticky top-0 z-50 border-b border-zinc-200/80 bg-zinc-50/85 backdrop-blur-md dark:border-zinc-800/80 dark:bg-zinc-950/85">
      <div className="mx-auto flex h-[var(--site-header-height)] max-w-6xl items-center justify-between gap-4 px-4 sm:px-6">
        <Link
          href={getLocalizedPath('/', locale)}
          className="inline-flex shrink-0 items-center rounded-md outline-offset-4 transition-opacity hover:opacity-85 focus-visible:outline focus-visible:outline-2 focus-visible:outline-zinc-400 dark:focus-visible:outline-zinc-500"
          aria-label={tr('header.brand_aria')}
        >
          <BrandLogo className="h-5 w-auto sm:h-6" />
        </Link>

        <div className="flex items-center gap-2 sm:gap-4">
          <nav className="hidden items-center gap-1 text-sm md:flex" aria-label="Primary">
            {nav.map(({ href, label, active }) => (
              <Link
                key={href}
                href={href}
                className={`rounded-md px-3 py-1.5 font-medium transition-colors ${
                  active
                    ? 'bg-zinc-200/80 text-zinc-900 dark:bg-zinc-800 dark:text-zinc-50'
                    : 'text-zinc-600 hover:bg-zinc-200/60 hover:text-zinc-900 dark:text-zinc-400 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100'
                }`}
              >
                {label}
              </Link>
            ))}
            <a
              href={GITHUB_URL}
              target="_blank"
              rel="noreferrer"
              className="hidden items-center gap-1 rounded-md px-3 py-1.5 font-medium text-zinc-600 transition-colors hover:bg-zinc-200/60 hover:text-zinc-900 lg:inline-flex dark:text-zinc-400 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100"
            >
              <span>{tr('header.nav.github')}</span>
              <span aria-hidden="true" className="text-xs opacity-70">↗</span>
            </a>
          </nav>

          <div className="flex items-center gap-1.5 sm:gap-2">
            {/* Plain <a>: /login and /:slug are served by the account app (app.html), not the marketing router. */}
            {auth
              ? (
                  <a
                    href={auth.href}
                    title={auth.name}
                    className="hidden items-center gap-2 rounded-full border border-zinc-200 bg-white/80 py-1 pr-3 pl-1 text-sm font-medium text-zinc-900 shadow-xs transition-colors hover:border-zinc-300 hover:bg-white sm:inline-flex dark:border-zinc-800 dark:bg-zinc-900/80 dark:text-zinc-100 dark:hover:border-zinc-700 dark:hover:bg-zinc-900"
                  >
                    {auth.avatarUrl
                      ? (
                          <img
                            src={auth.avatarUrl}
                            alt=""
                            className="size-6 rounded-full object-cover"
                          />
                        )
                      : (
                          <span className="flex size-6 items-center justify-center rounded-full bg-zinc-900 text-xs font-semibold text-zinc-50 dark:bg-zinc-100 dark:text-zinc-900">
                            {auth.name.charAt(0).toUpperCase()}
                          </span>
                        )}
                    <span>{tr('header.nav.dashboard')}</span>
                  </a>
                )
              : (
                  <a
                    href="/login"
                    className="hidden rounded-md px-3 py-1.5 text-sm font-medium text-zinc-600 transition-colors hover:bg-zinc-200/60 hover:text-zinc-900 sm:inline-flex dark:text-zinc-400 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100"
                  >
                    {tr('header.nav.sign_in')}
                  </a>
                )}
            <LanguageDropdown items={languageItems} ariaLabel={tr('header.switcher_aria')} />
            <ThemeToggle />
            <button
              type="button"
              onClick={() => setMenuOpen(prev => !prev)}
              aria-expanded={menuOpen}
              aria-label={menuOpen ? tr('header.menu_close') : tr('header.menu_open')}
              className="flex h-9 w-9 cursor-pointer items-center justify-center rounded-lg border border-zinc-200 bg-white/60 text-zinc-700 shadow-xs transition hover:bg-white hover:text-zinc-900 md:hidden dark:border-zinc-800 dark:bg-zinc-900/60 dark:text-zinc-300 dark:hover:bg-zinc-900 dark:hover:text-zinc-100"
            >
              {menuOpen
                ? (
                    <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true">
                      <path d="M6 6l12 12M18 6L6 18" />
                    </svg>
                  )
                : (
                    <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true">
                      <path d="M4 7h16M4 12h16M4 17h16" />
                    </svg>
                  )}
            </button>
          </div>
        </div>
      </div>

      {menuOpen && (
        <nav
          aria-label="Mobile navigation"
          className="border-t border-zinc-200/80 bg-zinc-50/95 px-4 py-3 backdrop-blur-md md:hidden dark:border-zinc-800/80 dark:bg-zinc-950/95"
        >
          <div className="flex flex-col gap-1">
            {nav.map(({ href, label, active }) => (
              <Link
                key={href}
                href={href}
                onClick={() => setMenuOpen(false)}
                className={`rounded-lg px-3 py-2.5 text-sm font-medium transition-colors ${
                  active
                    ? 'bg-zinc-200/80 text-zinc-900 dark:bg-zinc-800 dark:text-zinc-50'
                    : 'text-zinc-700 hover:bg-zinc-200/60 hover:text-zinc-900 dark:text-zinc-300 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100'
                }`}
              >
                {label}
              </Link>
            ))}
            <a
              href={GITHUB_URL}
              target="_blank"
              rel="noreferrer"
              onClick={() => setMenuOpen(false)}
              className="flex items-center justify-between rounded-lg px-3 py-2.5 text-sm font-medium text-zinc-700 transition-colors hover:bg-zinc-200/60 hover:text-zinc-900 dark:text-zinc-300 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100"
            >
              <span>{tr('header.nav.github')}</span>
              <span aria-hidden="true" className="text-xs opacity-70">↗</span>
            </a>
            {auth
              ? (
                  <a
                    href={auth.href}
                    className="flex items-center gap-2.5 rounded-lg px-3 py-2.5 text-sm font-medium text-zinc-900 transition-colors hover:bg-zinc-200/60 sm:hidden dark:text-zinc-100 dark:hover:bg-zinc-800/60"
                  >
                    {auth.avatarUrl
                      ? (
                          <img
                            src={auth.avatarUrl}
                            alt=""
                            className="size-6 rounded-full object-cover"
                          />
                        )
                      : (
                          <span className="flex size-6 items-center justify-center rounded-full bg-zinc-900 text-xs font-semibold text-zinc-50 dark:bg-zinc-100 dark:text-zinc-900">
                            {auth.name.charAt(0).toUpperCase()}
                          </span>
                        )}
                    <span>{tr('header.nav.dashboard')}</span>
                  </a>
                )
              : (
                  <a
                    href="/login"
                    className="rounded-lg px-3 py-2.5 text-sm font-medium text-zinc-700 transition-colors hover:bg-zinc-200/60 hover:text-zinc-900 sm:hidden dark:text-zinc-300 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100"
                  >
                    {tr('header.nav.sign_in')}
                  </a>
                )}
          </div>
        </nav>
      )}
    </header>
  )
}
