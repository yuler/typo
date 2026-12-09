import { useEffect } from 'react'
import { Footer } from '@/components/Footer'
import { Header } from '@/components/Header'
import { extractLocaleFromPath } from '@/lib/i18n'
import { resolvePageMeta } from '@/lib/meta'
import { RouterProvider } from '@/lib/router'
import { useRouter } from '@/lib/router-context'
import { BlogPage } from '@/pages/BlogPage'
import { DocsPage } from '@/pages/DocsPage'
import { DownloadsPage } from '@/pages/DownloadsPage'
import { HomePage } from '@/pages/HomePage'
import { ReleasesPage } from '@/pages/ReleasesPage'

function AppShell() {
  const { pathname } = useRouter()
  const { locale, routePath } = extractLocaleFromPath(pathname)

  useEffect(() => {
    const meta = resolvePageMeta(pathname)
    document.title = meta.title
    document.documentElement.lang = meta.lang
    const desc = document.querySelector('meta[name="description"]')
    if (desc)
      desc.setAttribute('content', meta.description)
  }, [pathname])

  function renderPage() {
    if (routePath === '/downloads')
      return <DownloadsPage locale={locale} />
    if (routePath === '/releases')
      return <ReleasesPage locale={locale} />
    if (routePath === '/docs')
      return <DocsPage locale={locale} />
    if (routePath.startsWith('/docs/'))
      return <DocsPage locale={locale} slug={routePath.slice('/docs/'.length)} />
    if (routePath === '/blog')
      return <BlogPage locale={locale} />
    if (routePath.startsWith('/blog/'))
      return <BlogPage locale={locale} slug={routePath.slice('/blog/'.length)} />
    return <HomePage locale={locale} />
  }

  return (
    <div className="flex min-h-screen flex-col">
      <Header locale={locale} />
      <div className="flex-1">{renderPage()}</div>
      <Footer locale={locale} />
    </div>
  )
}

export function App({ initialPath }: { initialPath?: string }) {
  return (
    <RouterProvider initialPath={initialPath}>
      <AppShell />
    </RouterProvider>
  )
}
