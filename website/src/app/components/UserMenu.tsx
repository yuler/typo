import type { Identity, IdentityAccount } from '@/lib/api'
import type { Locale } from '@/lib/i18n'
import { LanguagesIcon, LogOutIcon, MonitorSmartphoneIcon, ShieldIcon } from 'lucide-react'
import { Link, useNavigate } from 'react-router'
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar'
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuGroup,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuSeparator,
  DropdownMenuSub,
  DropdownMenuSubContent,
  DropdownMenuSubTrigger,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { api } from '@/lib/api'
import { localeFlags, localeNames, locales } from '@/lib/i18n'
import { useLocale } from '../i18n'
import { APP_PATHS } from '../paths'

export function UserMenu({ identity, account }: { identity: Identity, account?: IdentityAccount }) {
  const { locale, setLocale, t } = useLocale()
  const navigate = useNavigate()
  const name = account?.user.name ?? identity.name

  async function signOut() {
    try {
      await api.signOut()
    }
    finally {
      navigate(APP_PATHS.login, { replace: true })
    }
  }

  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        aria-label={t('app.user_menu_aria')}
        className="cursor-pointer rounded-full outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
      >
        <Avatar>
          {account && <AvatarImage src={account.user.avatar_url} alt="" />}
          <AvatarFallback>{name.charAt(0).toUpperCase()}</AvatarFallback>
        </Avatar>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-56">
        <DropdownMenuGroup>
          <DropdownMenuLabel className="flex flex-col gap-0.5">
            <span className="truncate text-sm font-medium text-foreground">{name}</span>
            <span className="truncate font-normal">{identity.email}</span>
          </DropdownMenuLabel>
        </DropdownMenuGroup>
        <DropdownMenuSeparator />
        {account && (
          <DropdownMenuItem render={<Link to={`/${account.slug}/sessions`} />}>
            <MonitorSmartphoneIcon />
            {t('app.nav.sessions')}
          </DropdownMenuItem>
        )}
        {identity.staff && (
          <DropdownMenuItem render={<Link to={APP_PATHS.admin} />}>
            <ShieldIcon />
            {t('app.nav.admin')}
          </DropdownMenuItem>
        )}
        <DropdownMenuSub>
          <DropdownMenuSubTrigger>
            <LanguagesIcon />
            {t('app.nav.language')}
          </DropdownMenuSubTrigger>
          <DropdownMenuSubContent>
            <DropdownMenuRadioGroup value={locale} onValueChange={value => setLocale(value as Locale)}>
              {locales.map(code => (
                <DropdownMenuRadioItem key={code} value={code}>
                  <span aria-hidden="true">{localeFlags[code]}</span>
                  {localeNames[code]}
                </DropdownMenuRadioItem>
              ))}
            </DropdownMenuRadioGroup>
          </DropdownMenuSubContent>
        </DropdownMenuSub>
        <DropdownMenuSeparator />
        <DropdownMenuItem onClick={signOut}>
          <LogOutIcon />
          {t('app.nav.sign_out')}
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  )
}
