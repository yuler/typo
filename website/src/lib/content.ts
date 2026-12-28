import type { ComponentType } from 'react'
import type { Locale } from '@/lib/i18n'
import { defaultLocale, locales } from '@/lib/i18n'
import { MARKETING_SECTIONS } from '@/lib/marketing-routes'

export const DOCS_OVERVIEW_SLUG = 'overview'

export const DOCS_NAV_ORDER = [
  'install-and-setup',
  'quickstart',
  'account',
  'slash-prompts',
  'faq',
] as const

interface MdxModule {
  default: ComponentType<{ components?: Record<string, ComponentType<any>> }>
  frontmatter?: Record<string, any>
}

export interface DocEntry {
  slug: string
  locale: Locale
  title: string
  description?: string
  sidebarOrder?: number
  Component: MdxModule['default']
}

export interface BlogEntry {
  slug: string
  locale: Locale
  title: string
  description?: string
  pubDate: Date
  draft?: boolean
  Component: MdxModule['default']
}

const docModules = import.meta.glob<MdxModule>('../content/docs/**/*.{md,mdx}', { eager: true })
const blogModules = import.meta.glob<MdxModule>('../content/blog/**/*.{md,mdx}', { eager: true })

function parsePath(filePath: string, prefix: string): { locale: Locale, slug: string } {
  const relative = filePath
    .replace(prefix, '')
    .replace(/\.(md|mdx)$/, '')
  const parts = relative.split('/').filter(Boolean)
  if (parts.length >= 2 && (locales as readonly string[]).includes(parts[0])) {
    return {
      locale: parts[0] as Locale,
      slug: parts.slice(1).join('/'),
    }
  }
  return {
    locale: defaultLocale,
    slug: parts.join('/'),
  }
}

const allDocs: DocEntry[] = Object.entries(docModules).map(([filePath, mod]) => {
  const { locale, slug } = parsePath(filePath, '../content/docs/')
  const fm = mod.frontmatter || {}
  return {
    slug,
    locale,
    title: fm.title || slug,
    description: fm.description,
    sidebarOrder: fm.sidebar?.order,
    Component: mod.default,
  }
})

const allBlogPosts: BlogEntry[] = Object.entries(blogModules)
  .map(([filePath, mod]) => {
    const { locale, slug } = parsePath(filePath, '../content/blog/')
    const fm = mod.frontmatter || {}
    return {
      slug,
      locale,
      title: fm.title || slug,
      description: fm.description,
      pubDate: fm.pubDate ? new Date(fm.pubDate) : new Date(),
      draft: Boolean(fm.draft),
      Component: mod.default,
    }
  })
  .filter(post => !post.draft)

export function getLocalizedDocs(locale: Locale): DocEntry[] {
  const bySlug = new Map<string, Partial<Record<Locale, DocEntry>>>()
  for (const doc of allDocs) {
    if (!bySlug.has(doc.slug))
      bySlug.set(doc.slug, {})
    bySlug.get(doc.slug)![doc.locale] = doc
  }

  const localized = [...bySlug.entries()]
    .map(([, map]) => map[locale] || map[defaultLocale])
    .filter((d): d is DocEntry => Boolean(d))

  const navOrder = [...DOCS_NAV_ORDER] as string[]
  const ordered = navOrder
    .map(slug => localized.find(d => d.slug === slug))
    .filter((d): d is DocEntry => Boolean(d))
  const rest = localized
    .filter(d => !navOrder.includes(d.slug) && d.slug !== DOCS_OVERVIEW_SLUG)
    .sort((a, b) => {
      const oa = a.sidebarOrder ?? 999
      const ob = b.sidebarOrder ?? 999
      if (oa !== ob)
        return oa - ob
      return a.title.localeCompare(b.title)
    })

  return [...ordered, ...rest]
}

export function getDocOverview(locale: Locale): DocEntry | undefined {
  return allDocs.find(d => d.slug === DOCS_OVERVIEW_SLUG && d.locale === locale)
    || allDocs.find(d => d.slug === DOCS_OVERVIEW_SLUG && d.locale === defaultLocale)
}

export function getDocBySlug(slug: string, locale: Locale): DocEntry | undefined {
  return allDocs.find(d => d.slug === slug && d.locale === locale)
    || allDocs.find(d => d.slug === slug && d.locale === defaultLocale)
}

export function getLocalizedBlogPosts(locale: Locale): BlogEntry[] {
  const bySlug = new Map<string, Partial<Record<Locale, BlogEntry>>>()
  for (const post of allBlogPosts) {
    if (!bySlug.has(post.slug))
      bySlug.set(post.slug, {})
    bySlug.get(post.slug)![post.locale] = post
  }

  return [...bySlug.entries()]
    .map(([, map]) => map[locale] || map[defaultLocale])
    .filter((p): p is BlogEntry => Boolean(p))
    .sort((a, b) => b.pubDate.getTime() - a.pubDate.getTime())
}

export function getBlogPostBySlug(slug: string, locale: Locale): BlogEntry | undefined {
  return allBlogPosts.find(p => p.slug === slug && p.locale === locale)
    || allBlogPosts.find(p => p.slug === slug && p.locale === defaultLocale)
}

export function getAllPrerenderRoutes(): string[] {
  const routes = new Set<string>()
  const docSlugs = [...new Set(allDocs.filter(d => d.slug !== DOCS_OVERVIEW_SLUG).map(d => d.slug))]
  const blogSlugs = [...new Set(allBlogPosts.map(p => p.slug))]

  for (const locale of locales) {
    const prefix = locale === defaultLocale ? '' : `/${locale}`
    routes.add(prefix || '/')
    for (const section of MARKETING_SECTIONS)
      routes.add(`${prefix}/${section}`)
    for (const slug of docSlugs)
      routes.add(`${prefix}/docs/${slug}`)
    for (const slug of blogSlugs)
      routes.add(`${prefix}/blog/${slug}`)
  }

  return [...routes]
}
