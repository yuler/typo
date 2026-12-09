import { getBlogPostBySlug, getDocBySlug } from '@/lib/content'
import { $t, bcp47Map, extractLocaleFromPath } from '@/lib/i18n'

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
