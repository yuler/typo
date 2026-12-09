import type { Locale } from '@/lib/i18n'
import { $t, getLocalizedPath } from '@/lib/i18n'
import { Link } from '@/lib/router'

export function Footer({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const year = new Date().getFullYear()

  return (
    <footer className="min-h-[var(--site-footer-height)] border-t border-zinc-200 py-10 dark:border-zinc-800">
      <div className="mx-auto flex max-w-5xl flex-col gap-6 px-4 text-sm text-zinc-600 sm:flex-row sm:items-center sm:justify-between sm:px-6 dark:text-zinc-400">
        <p>{tr('footer.copyright', { year })}</p>
        <div className="flex flex-wrap gap-4">
          <Link href={getLocalizedPath('/downloads', locale)} className="hover:text-zinc-900 dark:hover:text-zinc-100">
            {tr('footer.link.downloads')}
          </Link>
          <Link href={getLocalizedPath('/releases', locale)} className="hover:text-zinc-900 dark:hover:text-zinc-100">
            {tr('footer.link.releases')}
          </Link>
          <Link href={getLocalizedPath('/docs/quickstart', locale)} className="hover:text-zinc-900 dark:hover:text-zinc-100">
            {tr('footer.link.docs')}
          </Link>
          <Link href={getLocalizedPath('/blog', locale)} className="hover:text-zinc-900 dark:hover:text-zinc-100">
            {tr('footer.link.blog')}
          </Link>
        </div>
      </div>
    </footer>
  )
}
