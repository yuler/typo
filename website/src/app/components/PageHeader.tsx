import type { ReactNode } from 'react'
import { MenuIcon, PanelLeftCloseIcon, PanelLeftOpenIcon } from 'lucide-react'
import { useT } from '../i18n'
import { useAppShell } from './AppShell'

export function PageHeader({
  title,
  subtitle,
  actions,
}: {
  title: ReactNode
  subtitle?: ReactNode
  actions?: ReactNode
}) {
  const t = useT()
  const { collapsed, toggleCollapsed, openMobileNav } = useAppShell()

  return (
    <header className="sticky top-0 z-30 flex h-12 shrink-0 items-center justify-between gap-3 border-b border-border bg-background/90 px-4 backdrop-blur-sm sm:px-6">
      <div className="flex min-w-0 items-center gap-2.5">
        <button
          type="button"
          onClick={openMobileNav}
          className="inline-flex size-7 shrink-0 cursor-pointer items-center justify-center rounded-md text-muted-foreground transition-colors hover:bg-hover hover:text-foreground md:hidden"
          title={t('app.sidebar.open_menu')}
          aria-label={t('app.sidebar.open_menu')}
        >
          <MenuIcon className="size-4" />
        </button>
        <button
          type="button"
          onClick={toggleCollapsed}
          className="hidden size-7 shrink-0 cursor-pointer items-center justify-center rounded-md text-muted-foreground transition-colors hover:bg-hover hover:text-foreground md:inline-flex"
          title={collapsed ? t('app.sidebar.expand') : t('app.sidebar.collapse')}
          aria-label={collapsed ? t('app.sidebar.expand') : t('app.sidebar.collapse')}
        >
          {collapsed ? <PanelLeftOpenIcon className="size-4" /> : <PanelLeftCloseIcon className="size-4" />}
        </button>
        <div className="flex min-w-0 items-baseline gap-2.5">
          <h1 className="truncate text-sm font-semibold tracking-tight">{title}</h1>
          {subtitle && (
            <span className="hidden truncate text-xs text-muted-foreground sm:inline">{subtitle}</span>
          )}
        </div>
      </div>
      {actions && <div className="flex shrink-0 items-center gap-2">{actions}</div>}
    </header>
  )
}
