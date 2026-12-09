import type { Locale } from '@/lib/i18n'
import { LanguageDropdown } from '@/components/LanguageDropdown'
import { ThemeToggle } from '@/components/ThemeToggle'
import { $t, getLocalizedPath, localeFlags, localeNames, locales } from '@/lib/i18n'
import { Link } from '@/lib/router'
import { useRouter } from '@/lib/router-context'

export function Header({ locale }: { locale: Locale }) {
  const { pathname } = useRouter()
  const tr = $t(locale)

  function makeLink(href: string, label: string) {
    const lPath = getLocalizedPath(href, locale)
    const active = pathname === lPath || (lPath !== '/' && pathname.startsWith(`${lPath}/`))
    return { href: lPath, label, active }
  }

  const nav = [
    makeLink('/docs', tr('header.nav.docs')),
    makeLink('/blog', tr('header.nav.blog')),
  ]

  const languageItems = locales.map(code => ({
    code,
    name: localeNames[code],
    flag: localeFlags[code],
    href: getLocalizedPath(pathname, code),
    active: code === locale,
  }))

  return (
    <header className="sticky top-0 z-50 border-b border-zinc-200/80 bg-zinc-50/80 backdrop-blur-md dark:border-zinc-700/80 dark:bg-zinc-900/90">
      <div className="mx-auto flex h-[var(--site-header-height)] max-w-5xl items-center justify-between gap-4 px-4 sm:px-6">
        <Link
          href={getLocalizedPath('/', locale)}
          className="flex size-14 shrink-0 items-center justify-center rounded-md outline-offset-2 transition-opacity hover:opacity-90 focus-visible:outline focus-visible:outline-2 focus-visible:outline-zinc-400 dark:focus-visible:outline-zinc-500"
          aria-label={tr('header.brand_aria')}
        >
          <img src="/logo.png" alt={tr('brand.name')} className="h-full w-full rounded-md object-contain" decoding="async" />
        </Link>

        <nav className="flex items-center gap-1 text-sm">
          {nav.map(({ href, label, active }) => (
            <Link
              key={href}
              href={href}
              className={`rounded-md px-3 py-1.5 transition-colors ${
                active
                  ? 'bg-zinc-200/80 text-zinc-900 dark:bg-zinc-800 dark:text-zinc-50'
                  : 'text-zinc-600 hover:bg-zinc-200/60 hover:text-zinc-900 dark:text-zinc-400 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100'
              }`}
            >
              {label}
            </Link>
          ))}
          <LanguageDropdown items={languageItems} ariaLabel={tr('header.switcher_aria')} />
          <ThemeToggle />
        </nav>
      </div>
    </header>
  )
}
