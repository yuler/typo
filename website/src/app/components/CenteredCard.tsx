import type { ReactNode } from 'react'
import type { Locale } from '@/lib/i18n'
import { LanguagesIcon, MoonIcon, SunIcon } from 'lucide-react'
import { BrandLogo } from '@/components/BrandLogo'
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { localeFlags, localeNames, locales } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { useLocale } from '../i18n'
import { useAppTheme } from '../shortcuts'

/** Full-height monochrome centered workspace for signed-out / pre-account flows (login, onboarding, device). */
export function CenteredCard({
  title,
  description,
  icon,
  className,
  children,
}: {
  title: ReactNode
  description?: ReactNode
  icon?: ReactNode
  className?: string
  children: ReactNode
}) {
  const { locale, setLocale, t } = useLocale()
  const { dark, toggleDark } = useAppTheme()

  return (
    <div className="flex min-h-dvh flex-col bg-background text-foreground">
      <header className="flex h-12 shrink-0 items-center justify-between border-b border-border px-4 sm:px-6">
        <a
          href="/"
          className="inline-flex items-center rounded-md outline-offset-4 transition-opacity hover:opacity-85"
          aria-label="typo"
        >
          <BrandLogo className="h-5 w-auto" />
        </a>

        <div className="flex items-center gap-1.5">
          <DropdownMenu>
            <DropdownMenuTrigger
              aria-label={t('app.nav.language')}
              className="inline-flex h-7 cursor-pointer items-center gap-1 rounded-md border border-border bg-panel px-2 text-[11px] text-muted-foreground outline-none transition-colors hover:bg-hover hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/50"
            >
              <LanguagesIcon className="size-3.5" />
              <span className="uppercase">{locale}</span>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end">
              <DropdownMenuRadioGroup value={locale} onValueChange={value => setLocale(value as Locale)}>
                {locales.map(code => (
                  <DropdownMenuRadioItem key={code} value={code}>
                    <span aria-hidden="true">{localeFlags[code]}</span>
                    {localeNames[code]}
                  </DropdownMenuRadioItem>
                ))}
              </DropdownMenuRadioGroup>
            </DropdownMenuContent>
          </DropdownMenu>

          <button
            type="button"
            onClick={toggleDark}
            aria-label={dark ? t('app.theme.light') : t('app.theme.dark')}
            title={dark ? t('app.theme.light') : t('app.theme.dark')}
            className="inline-flex size-7 cursor-pointer items-center justify-center rounded-md border border-border bg-panel text-muted-foreground transition-colors hover:bg-hover hover:text-foreground"
          >
            {dark ? <SunIcon className="size-3.5" /> : <MoonIcon className="size-3.5" />}
          </button>
        </div>
      </header>

      <main className="flex flex-1 items-center justify-center p-4 sm:p-6">
        <div className={cn('w-full max-w-sm rounded-lg border border-border bg-panel p-6 text-center', className)}>
          <div className="mb-5 flex flex-col items-center gap-1.5">
            {icon && (
              <div className="mb-1.5 flex size-11 items-center justify-center rounded-md border border-border bg-background text-muted-foreground">
                {icon}
              </div>
            )}
            <h1 className="text-lg font-semibold tracking-tight">{title}</h1>
            {description && <p className="text-xs leading-relaxed text-muted-foreground">{description}</p>}
          </div>
          {children}
        </div>
      </main>

      <footer className="shrink-0 border-t border-border px-4 py-3 text-center text-xs text-muted-foreground">
        <a href="/" className="transition-colors hover:text-foreground">
          ←
          {' '}
          {t('app.nav.back_home')}
        </a>
      </footer>
    </div>
  )
}

export function FormError({ children }: { children?: ReactNode }) {
  if (!children)
    return null
  return <p role="alert" className="text-xs text-red-500 dark:text-red-400">{children}</p>
}
