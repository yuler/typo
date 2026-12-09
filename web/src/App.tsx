import { useEffect } from 'react'
import { Footer } from '@/components/Footer'
import { Header } from '@/components/Header'
import { getBlogPostBySlug, getDocBySlug } from '@/lib/content'
import { $t, bcp47Map, extractLocaleFromPath } from '@/lib/i18n'
import { RouterProvider, useRouter } from '@/lib/router'
import { BlogPage } from '@/pages/BlogPage'
import { DocsPage } from '@/pages/DocsPage'
import { DownloadsPage } from '@/pages/DownloadsPage'
import { HomePage } from '@/pages/HomePage'
import { ReleasesPage } from '@/pages/ReleasesPage'

export function resolvePageMeta(pathname: string): { title: string, description: string, lang: string } {
  const { locale, routePath } = extractLocaleFromPath(pathname)
  const tr = $t(locale)
  const lang = bcp47Map[locale]

  if (routePath === '/downloads') {
    return { title: tr('page.downloads.title'), description: tr('page.downloads.description'), lang }
  }
  if (routePath === '/releases') {
    return { title: tr('page.releases.title'), description: tr('page.releases.description'), lang }
  }
  if (routePath === '/docs') {
    return { title: tr('page.docs.title'), description: tr('page.docs.description'), lang }
  }
  if (routePath.startsWith('/docs/')) {
    const slug = routePath.slice('/docs/'.length)
    const doc = getDocBySlug(slug, locale)
    return {
      title: doc ? `${doc.title} — ${tr('brand.name')}` : tr('page.docs.title'),
      description: doc?.description || tr('docs.default_description'),
      lang,
    }
  }
  if (routePath === '/blog') {
    return { title: tr('page.blog.title'), description: tr('page.blog.description'), lang }
  }
  if (routePath.startsWith('/blog/')) {
    const slug = routePath.slice('/blog/'.length)
    const post = getBlogPostBySlug(slug, locale)
    return {
      title: post ? `${post.title} — ${tr('brand.name')}` : tr('page.blog.title'),
      description: post?.description || tr('page.blog.description'),
      lang,
    }
  }

  return {
    title: tr('page.home.title'),
    description: tr('base.default_description'),
    lang,
  }
}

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
