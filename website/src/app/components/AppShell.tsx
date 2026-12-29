import type { Identity, IdentityAccount } from '@/lib/api'
import { ChevronsUpDownIcon } from 'lucide-react'
import { Link, Outlet, useParams, useRouteLoaderData } from 'react-router'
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
import { useT } from '../i18n'
import { UserMenu } from './UserMenu'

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

export function AccountAvatar({ account, className }: { account: IdentityAccount, className?: string }) {
  return (
    <Avatar className={className}>
      <AvatarImage src={account.user.avatar_url} alt="" />
      <AvatarFallback>{account.name.charAt(0).toUpperCase()}</AvatarFallback>
    </Avatar>
  )
}

function AccountSwitcher({ accounts, current }: { accounts: IdentityAccount[], current?: IdentityAccount }) {
  const t = useT()
  if (accounts.length === 0)
    return null

  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        aria-label={t('app.account_switcher_aria')}
        className="flex cursor-pointer items-center gap-2 rounded-md px-2 py-1.5 text-sm font-medium outline-none transition-colors hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50 data-popup-open:bg-muted"
      >
        <span className="max-w-40 truncate">{current?.name ?? accounts[0]!.name}</span>
        <ChevronsUpDownIcon className="size-4 text-muted-foreground" />
      </DropdownMenuTrigger>
      <DropdownMenuContent className="w-64">
        <DropdownMenuGroup>
          <DropdownMenuLabel>{t('app.nav.accounts')}</DropdownMenuLabel>
        </DropdownMenuGroup>
        <DropdownMenuRadioGroup value={current?.slug ?? ''}>
          {accounts.map(account => (
            <DropdownMenuRadioItem key={account.slug} value={account.slug} closeOnClick render={<Link to={`/${account.slug}`} />}>
              <AccountAvatar account={account} className="size-6" />
              <span className="flex min-w-0 flex-col">
                <span className="truncate font-medium">{account.name}</span>
                <span className="truncate text-xs text-muted-foreground">
                  @
                  {account.slug}
                </span>
              </span>
            </DropdownMenuRadioItem>
          ))}
        </DropdownMenuRadioGroup>
      </DropdownMenuContent>
    </DropdownMenu>
  )
}

/** Signed-in layout: logo, account switcher and user menu (not the marketing Header/Footer). */
export function AppShell() {
  const identity = useIdentity()
  const current = useCurrentAccount()
  const homeAccount = current ?? identity.accounts[0]

  return (
    <div className="flex min-h-screen flex-col">
      <header className="sticky top-0 z-40 border-b border-border/80 bg-background/85 backdrop-blur-md">
        <div className="mx-auto flex h-14 max-w-4xl items-center justify-between gap-4 px-4 sm:px-8">
          <div className="flex min-w-0 items-center gap-3">
            <Link
              to={homeAccount ? `/${homeAccount.slug}` : '/'}
              className="shrink-0 rounded-md outline-offset-4 transition-opacity hover:opacity-85"
              aria-label="typo"
            >
              <BrandLogo className="h-5 w-auto" />
            </Link>
            <span className="text-muted-foreground/60" aria-hidden="true">/</span>
            <AccountSwitcher accounts={identity.accounts} current={current} />
          </div>
          <UserMenu identity={identity} account={homeAccount} />
        </div>
      </header>
      <main className="mx-auto w-full max-w-4xl flex-1 px-4 py-10 sm:px-8">
        <Outlet />
      </main>
    </div>
  )
}
