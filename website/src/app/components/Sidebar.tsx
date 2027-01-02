import type { Identity, IdentityAccount } from '@/lib/api'
import type { Locale } from '@/lib/i18n'
import {
  ActivityIcon,
  ChevronsUpDownIcon,
  KeyboardIcon,
  LanguagesIcon,
  LayoutDashboardIcon,
  LogOutIcon,
  MonitorSmartphoneIcon,
  MoonIcon,
  ShieldIcon,
  SunIcon,
  XIcon,
} from 'lucide-react'
import { Link, useLocation } from 'react-router'
import { BrandLogo } from '@/components/BrandLogo'
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar'
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuGroup,
  DropdownMenuLabel,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { localeFlags, localeNames, locales } from '@/lib/i18n'
import { avatarInitial } from '@/lib/utils'
import { useLocale } from '../i18n'
import { APP_PATHS } from '../paths'

const JOBS_URL = '/admin/jobs'

export interface SidebarProps {
  identity: Identity
  account?: IdentityAccount
  collapsed: boolean
  mobileOpen: boolean
  dark: boolean
  sessionCount: number | null
  onCloseMobile: () => void
  onToggleDark: () => void
  onOpenShortcuts: () => void
  onSignOut: () => void
}

function AccountAvatar({ account, name, className }: { account?: IdentityAccount, name: string, className?: string }) {
  return (
    <Avatar className={className}>
      {account && <AvatarImage src={account.user.avatar_url} alt="" />}
      <AvatarFallback className="text-[11px] font-semibold">{avatarInitial(name)}</AvatarFallback>
    </Avatar>
  )
}

function AccountSwitcher({
  accounts,
  current,
  collapsed,
  onSelect,
}: {
  accounts: IdentityAccount[]
  current?: IdentityAccount
  collapsed: boolean
  onSelect?: () => void
}) {
  const { t } = useLocale()
  if (accounts.length === 0)
    return null

  const active = current ?? accounts[0]!

  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        aria-label={t('app.account_switcher_aria')}
        title={active.name}
        className={`flex w-full cursor-pointer items-center rounded-md border border-border bg-background text-xs font-medium outline-none transition-colors hover:bg-hover focus-visible:ring-2 focus-visible:ring-ring/50 data-popup-open:bg-hover ${
          collapsed ? 'h-8 justify-center px-0' : 'justify-between gap-2 px-2 py-1.5'
        }`}
      >
        <span className="flex min-w-0 items-center gap-2">
          <AccountAvatar account={active} name={active.name} className="size-5 shrink-0" />
          {!collapsed && <span className="truncate">{active.name}</span>}
        </span>
        {!collapsed && <ChevronsUpDownIcon className="size-3.5 shrink-0 text-muted-foreground" />}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" className="w-60">
        <DropdownMenuGroup>
          <DropdownMenuLabel>{t('app.nav.accounts')}</DropdownMenuLabel>
        </DropdownMenuGroup>
        <DropdownMenuRadioGroup value={active.slug}>
          {accounts.map(item => (
            <DropdownMenuRadioItem
              key={item.slug}
              value={item.slug}
              closeOnClick
              onClick={onSelect}
              render={<Link to={`/${item.slug}`} />}
            >
              <AccountAvatar account={item} name={item.name} className="size-6" />
              <span className="flex min-w-0 flex-col">
                <span className="truncate font-medium">{item.name}</span>
                <span className="font-mono-tabular truncate text-[11px] text-muted-foreground">
                  @
                  {item.slug}
                </span>
              </span>
            </DropdownMenuRadioItem>
          ))}
        </DropdownMenuRadioGroup>
      </DropdownMenuContent>
    </DropdownMenu>
  )
}

function LanguageButton({ collapsed }: { collapsed: boolean }) {
  const { locale, setLocale, t } = useLocale()

  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        aria-label={t('app.nav.language')}
        title={t('app.nav.language')}
        className={`inline-flex cursor-pointer items-center justify-center rounded-md border border-border bg-background text-muted-foreground outline-none transition-colors hover:bg-subtle hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/50 ${
          collapsed ? 'size-8' : 'h-7 gap-1 px-2 text-[11px]'
        }`}
      >
        <LanguagesIcon className="size-3.5 shrink-0" />
        {!collapsed && <span className="uppercase">{locale}</span>}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" side="top">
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
  )
}

interface NavEntry {
  id: 'overview' | 'sessions' | 'admin'
  label: string
  to: string
  shortcut: string
  icon: typeof LayoutDashboardIcon
  count?: number | null
}

function useNavEntries(identity: Identity, account?: IdentityAccount, sessionCount?: number | null) {
  const { t } = useLocale()
  const { pathname } = useLocation()
  const slug = account?.slug ?? identity.accounts[0]?.slug

  const primary: NavEntry[] = slug
    ? [
        {
          id: 'overview',
          label: t('app.nav.overview'),
          to: `/${slug}`,
          shortcut: '1',
          icon: LayoutDashboardIcon,
        },
        {
          id: 'sessions',
          label: t('app.nav.sessions'),
          to: `/${slug}/sessions`,
          shortcut: '2',
          icon: MonitorSmartphoneIcon,
          count: sessionCount,
        },
      ]
    : []

  const staff: NavEntry[] = identity.staff
    ? [
        {
          id: 'admin',
          label: t('app.nav.admin'),
          to: APP_PATHS.admin,
          shortcut: '3',
          icon: ShieldIcon,
        },
      ]
    : []

  const isActive = (entry: NavEntry) => pathname === entry.to

  return { primary, staff, isActive }
}

function SidebarNavItem({
  entry,
  active,
  collapsed,
  onClick,
}: {
  entry: NavEntry
  active: boolean
  collapsed: boolean
  onClick?: () => void
}) {
  const Icon = entry.icon
  return (
    <Link
      to={entry.to}
      onClick={onClick}
      title={`${entry.label} (${entry.shortcut})`}
      className={`relative flex items-center rounded-md text-xs transition-colors ${
        collapsed ? 'h-9 w-full justify-center' : 'w-full justify-between px-2.5 py-2'
      } ${
        active
          ? 'bg-primary font-medium text-primary-foreground'
          : 'text-muted-foreground hover:bg-hover hover:text-foreground'
      }`}
    >
      {collapsed
        ? (
            <>
              <Icon className="size-4" />
              {typeof entry.count === 'number' && entry.count > 0 && (
                <span
                  className={`font-mono-tabular absolute top-1 right-1 rounded px-1 py-0.5 text-[9px] leading-none ${
                    active ? 'bg-primary-foreground text-primary' : 'bg-subtle text-muted-foreground'
                  }`}
                >
                  {entry.count}
                </span>
              )}
            </>
          )
        : (
            <>
              <span className="flex min-w-0 items-center gap-2">
                <Icon className="size-3.5 shrink-0 opacity-85" />
                <span className="truncate">{entry.label}</span>
              </span>
              {typeof entry.count === 'number'
                ? (
                    <span className="font-mono-tabular text-[11px] opacity-75">{entry.count}</span>
                  )
                : (
                    <span className="font-mono-tabular text-[10px] opacity-45">{entry.shortcut}</span>
                  )}
            </>
          )}
    </Link>
  )
}

export function MobileBottomNav({
  identity,
  account,
  sessionCount,
}: {
  identity: Identity
  account?: IdentityAccount
  sessionCount: number | null
}) {
  const { primary, staff, isActive } = useNavEntries(identity, account, sessionCount)
  const items = [...primary, ...staff]
  if (items.length === 0)
    return null

  return (
    <nav
      aria-label="Primary"
      className="shrink-0 border-t border-border bg-panel pb-[env(safe-area-inset-bottom)] md:hidden"
    >
      <div className="grid h-13" style={{ gridTemplateColumns: `repeat(${items.length}, minmax(0, 1fr))` }}>
        {items.map((item) => {
          const active = isActive(item)
          const Icon = item.icon
          return (
            <Link
              key={item.id}
              to={item.to}
              className={`flex flex-col items-center justify-center gap-1 text-[10.5px] transition-colors ${
                active ? 'font-semibold text-foreground' : 'text-muted-foreground'
              }`}
            >
              <Icon className="size-4" strokeWidth={active ? 2.25 : 1.75} />
              <span className="flex items-center gap-1 leading-none">
                <span>{item.label}</span>
                {typeof item.count === 'number' && item.count > 0 && (
                  <span className="font-mono-tabular text-[9.5px] opacity-65">{item.count}</span>
                )}
              </span>
            </Link>
          )
        })}
      </div>
    </nav>
  )
}

export function Sidebar({
  identity,
  account,
  collapsed,
  mobileOpen,
  dark,
  sessionCount,
  onCloseMobile,
  onToggleDark,
  onOpenShortcuts,
  onSignOut,
}: SidebarProps) {
  const { t } = useLocale()
  const { primary, staff, isActive } = useNavEntries(identity, account, sessionCount)
  const displayName = account?.user.name ?? identity.name

  function renderBody(isCollapsed: boolean, isMobile = false) {
    return (
      <>
        <div className="space-y-4">
          <div className={`flex items-center ${isCollapsed ? 'justify-center' : 'justify-between px-1'}`}>
            <a
              href="/"
              className="inline-flex items-center gap-2 rounded-md outline-offset-4 transition-opacity hover:opacity-85"
              aria-label="typo"
              title={t('app.nav.back_home')}
            >
              {isCollapsed
                ? (
                    <span className="font-mono-tabular flex size-6 items-center justify-center rounded bg-primary text-xs font-bold text-primary-foreground">
                      t
                    </span>
                  )
                : (
                    <BrandLogo className="h-5 w-auto" />
                  )}
            </a>
            {isMobile && (
              <button
                type="button"
                onClick={onCloseMobile}
                className="inline-flex size-7 cursor-pointer items-center justify-center rounded-md text-muted-foreground hover:bg-hover hover:text-foreground"
                aria-label={t('app.shortcuts.close')}
              >
                <XIcon className="size-4" />
              </button>
            )}
          </div>

          <AccountSwitcher
            accounts={identity.accounts}
            current={account}
            collapsed={isCollapsed}
            onSelect={isMobile ? onCloseMobile : undefined}
          />

          <nav className="space-y-1" aria-label="Console">
            {primary.map(entry => (
              <SidebarNavItem
                key={entry.id}
                entry={entry}
                active={isActive(entry)}
                collapsed={isCollapsed}
                onClick={isMobile ? onCloseMobile : undefined}
              />
            ))}

            {staff.length > 0 && (
              <div className="pt-3">
                {!isCollapsed && (
                  <div className="mb-1.5 px-2.5 text-[10px] font-medium tracking-wider text-muted-foreground uppercase">
                    {t('app.nav.staff_section')}
                  </div>
                )}
                {isCollapsed && <div className="my-2 border-t border-border" />}
                <div className="space-y-1">
                  {staff.map(entry => (
                    <SidebarNavItem
                      key={entry.id}
                      entry={entry}
                      active={isActive(entry)}
                      collapsed={isCollapsed}
                      onClick={isMobile ? onCloseMobile : undefined}
                    />
                  ))}
                  <a
                    href={JOBS_URL}
                    title={t('admin.jobs_description')}
                    className={`flex items-center rounded-md text-xs text-muted-foreground transition-colors hover:bg-hover hover:text-foreground ${
                      isCollapsed ? 'h-9 w-full justify-center' : 'w-full justify-between px-2.5 py-2'
                    }`}
                  >
                    {isCollapsed
                      ? <ActivityIcon className="size-4" />
                      : (
                          <>
                            <span className="flex min-w-0 items-center gap-2">
                              <ActivityIcon className="size-3.5 shrink-0 opacity-85" />
                              <span className="truncate">{t('admin.jobs')}</span>
                            </span>
                            <span aria-hidden="true" className="text-[10px] opacity-60">↗</span>
                          </>
                        )}
                  </a>
                </div>
              </div>
            )}
          </nav>
        </div>

        <div className="space-y-2 border-t border-border pt-3 text-[11px] text-muted-foreground">
          {!isCollapsed && (
            <div className="flex items-center gap-2 px-1 pb-1">
              <AccountAvatar account={account} name={displayName} className="size-6 shrink-0" />
              <div className="min-w-0 flex-1">
                <div className="truncate text-xs font-medium text-foreground">{displayName}</div>
                <div className="truncate text-[10.5px] text-muted-foreground">{identity.email}</div>
              </div>
            </div>
          )}

          <div className={`flex items-center ${isCollapsed ? 'flex-col gap-1.5' : 'justify-between gap-1.5'}`}>
            <button
              type="button"
              onClick={onToggleDark}
              className={`inline-flex cursor-pointer items-center justify-center rounded-md border border-border bg-background text-muted-foreground transition-colors hover:bg-subtle hover:text-foreground ${
                isCollapsed ? 'size-8' : 'h-7 flex-1 gap-1.5'
              }`}
              title={dark ? t('app.theme.light') : t('app.theme.dark')}
              aria-label={dark ? t('app.theme.light') : t('app.theme.dark')}
            >
              {dark ? <SunIcon className="size-3.5" /> : <MoonIcon className="size-3.5" />}
              {!isCollapsed && <span>{dark ? t('app.theme.light_short') : t('app.theme.dark_short')}</span>}
            </button>

            <LanguageButton collapsed={isCollapsed} />

            {!isMobile && (
              <button
                type="button"
                onClick={onOpenShortcuts}
                className={`inline-flex cursor-pointer items-center justify-center rounded-md border border-border bg-background text-muted-foreground transition-colors hover:bg-subtle hover:text-foreground ${
                  isCollapsed ? 'size-8' : 'h-7 gap-1 px-2'
                }`}
                title={t('app.shortcuts.title')}
                aria-label={t('app.shortcuts.title')}
              >
                <KeyboardIcon className="size-3.5" />
                {!isCollapsed && <span className="font-mono-tabular">?</span>}
              </button>
            )}
          </div>

          <button
            type="button"
            onClick={onSignOut}
            title={t('app.nav.sign_out')}
            className={`inline-flex w-full cursor-pointer items-center justify-center gap-1.5 rounded-md border border-border-strong bg-background text-[11px] text-muted-foreground transition-colors hover:bg-subtle hover:text-foreground ${
              isCollapsed ? 'h-8' : 'h-7'
            }`}
          >
            <LogOutIcon className="size-3.5" />
            {!isCollapsed && <span>{t('app.nav.sign_out')}</span>}
          </button>
        </div>
      </>
    )
  }

  return (
    <>
      <aside
        className={`hidden shrink-0 flex-col justify-between border-r border-border bg-panel transition-[width] duration-150 md:flex ${
          collapsed ? 'w-[54px] px-2 py-3.5' : 'w-[220px] p-3.5'
        }`}
      >
        {renderBody(collapsed)}
      </aside>

      <div
        aria-hidden={!mobileOpen}
        className={`fixed inset-0 z-50 flex transition-opacity duration-200 motion-reduce:transition-none md:hidden ${
          mobileOpen ? 'pointer-events-auto opacity-100' : 'pointer-events-none opacity-0'
        }`}
        onClick={onCloseMobile}
      >
        <div className="absolute inset-0 bg-black/40 backdrop-blur-[1px]" />
        <aside
          className={`relative flex h-full w-[260px] max-w-[82vw] flex-col justify-between border-r border-border-strong bg-panel p-4 shadow-2xl transition-transform duration-200 ease-out motion-reduce:transition-none ${
            mobileOpen ? 'translate-x-0' : '-translate-x-full'
          }`}
          onClick={event => event.stopPropagation()}
        >
          {renderBody(false, true)}
        </aside>
      </div>
    </>
  )
}
