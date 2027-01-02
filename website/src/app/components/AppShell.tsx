import type { Identity, IdentityAccount } from '@/lib/api'
import { createContext, use, useCallback, useEffect, useMemo, useState } from 'react'
import { Outlet, useNavigate, useNavigation, useParams, useRouteLoaderData } from 'react-router'
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar'
import { api } from '@/lib/api'
import { clearAuthSummary } from '@/lib/auth-cache'
import { avatarInitial } from '@/lib/utils'
import { APP_PATHS } from '../paths'
import { isEditableTarget, useAppTheme, useKeydown } from '../shortcuts'
import { ShortcutHelpModal } from './ShortcutHelpModal'
import { MobileBottomNav, Sidebar } from './Sidebar'

const SIDEBAR_STORAGE_KEY = 'typo:sidebar-collapsed'

interface AppShellContextValue {
  collapsed: boolean
  toggleCollapsed: () => void
  openMobileNav: () => void
  setSessionCount: (count: number) => void
}

const AppShellContext = createContext<AppShellContextValue>({
  collapsed: false,
  toggleCollapsed: () => {},
  openMobileNav: () => {},
  setSessionCount: () => {},
})

export function useAppShell() {
  return use(AppShellContext)
}

export function useIdentity(): Identity {
  return useRouteLoaderData('identity') as Identity
}

/** The account in the URL (`/:slug`), else the active or first account. */
export function useCurrentAccount(): IdentityAccount | undefined {
  const identity = useIdentity()
  const { slug } = useParams()
  return identity.accounts.find(a => a.slug === slug)
    ?? (slug ? undefined : identity.accounts.find(a => a.active) ?? identity.accounts[0])
}

export function AccountAvatar({ account, name, className }: { account: IdentityAccount, name?: string, className?: string }) {
  return (
    <Avatar className={className}>
      <AvatarImage src={account.user.avatar_url} alt="" />
      <AvatarFallback>{avatarInitial(name ?? account.user.name)}</AvatarFallback>
    </Avatar>
  )
}

/** Signed-in console shell: Airways-style collapsible sidebar + full-height main workspace. */
export function AppShell() {
  const identity = useIdentity()
  const current = useCurrentAccount()
  const homeAccount = current ?? identity.accounts[0]
  const navigate = useNavigate()
  const navigation = useNavigation()
  const { dark, toggleDark } = useAppTheme()

  const [collapsed, setCollapsed] = useState<boolean>(() => {
    if (typeof window === 'undefined')
      return false
    try {
      return localStorage.getItem(SIDEBAR_STORAGE_KEY) === '1'
    }
    catch {
      return false
    }
  })
  const [mobileOpen, setMobileOpen] = useState(false)
  const [shortcutHelpOpen, setShortcutHelpOpen] = useState(false)
  const [sessionCount, setSessionCount] = useState<number | null>(null)

  useEffect(() => {
    try {
      localStorage.setItem(SIDEBAR_STORAGE_KEY, collapsed ? '1' : '0')
    }
    catch {
      // Ignore storage errors
    }
  }, [collapsed])

  const toggleCollapsed = useCallback(() => setCollapsed(prev => !prev), [])
  const openMobileNav = useCallback(() => setMobileOpen(true), [])

  const handleSignOut = useCallback(async () => {
    clearAuthSummary()
    try {
      await api.signOut()
    }
    finally {
      navigate(APP_PATHS.login, { replace: true })
    }
  }, [navigate])

  useKeydown((event) => {
    if (event.metaKey || event.ctrlKey || event.altKey)
      return
    if (isEditableTarget(event.target))
      return

    if (event.key === '?') {
      event.preventDefault()
      setShortcutHelpOpen(prev => !prev)
      return
    }
    if (shortcutHelpOpen)
      return

    const slug = homeAccount?.slug
    if (event.key === '1' && slug) {
      event.preventDefault()
      navigate(`/${slug}`)
    }
    else if (event.key === '2' && slug) {
      event.preventDefault()
      navigate(`/${slug}/sessions`)
    }
    else if (event.key === '3' && identity.staff) {
      event.preventDefault()
      navigate(APP_PATHS.admin)
    }
    else if (event.key === '[') {
      event.preventDefault()
      setCollapsed(prev => !prev)
    }
    else if (event.key === 't') {
      event.preventDefault()
      toggleDark()
    }
  })

  const contextValue = useMemo<AppShellContextValue>(() => ({
    collapsed,
    toggleCollapsed,
    openMobileNav,
    setSessionCount,
  }), [collapsed, toggleCollapsed, openMobileNav])

  const isLoading = navigation.state !== 'idle'

  return (
    <AppShellContext value={contextValue}>
      <div className="flex h-dvh flex-col overflow-hidden bg-background text-foreground">
        <div className="flex min-h-0 flex-1 overflow-hidden">
          <Sidebar
            identity={identity}
            account={homeAccount}
            collapsed={collapsed}
            mobileOpen={mobileOpen}
            dark={dark}
            sessionCount={sessionCount}
            onCloseMobile={() => setMobileOpen(false)}
            onToggleDark={toggleDark}
            onOpenShortcuts={() => setShortcutHelpOpen(true)}
            onSignOut={handleSignOut}
          />

          <main className="relative flex h-full min-w-0 flex-1 flex-col overflow-y-auto">
            {isLoading && <div className="typo-topbar-loader" aria-hidden="true" />}
            <Outlet />
          </main>
        </div>

        <MobileBottomNav
          identity={identity}
          account={homeAccount}
          sessionCount={sessionCount}
        />

        <ShortcutHelpModal
          open={shortcutHelpOpen}
          staff={identity.staff}
          onClose={() => setShortcutHelpOpen(false)}
        />
      </div>
    </AppShellContext>
  )
}
