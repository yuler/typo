// Marketing (prerendered) route rules, shared by the prerender route list, the
// Vite dev/preview fallback and the RESERVED_SLUGS test. Keep free of Vite-only APIs.

export const MARKETING_LOCALE_PREFIXES = ['zh', 'jp', 'ja'] as const

/** Top-level marketing sections; `docs` and `blog` also have `/:slug` pages. */
export const MARKETING_SECTIONS = ['downloads', 'releases', 'docs', 'blog'] as const

const NESTED_SECTIONS: readonly string[] = ['docs', 'blog']

/** True when `pathname` is served by the marketing site (index.html), not the account app. */
export function isMarketingPath(pathname: string): boolean {
  const segments = pathname.split(/[?#]/)[0]!.split('/').filter(Boolean)
  if ((MARKETING_LOCALE_PREFIXES as readonly string[]).includes(segments[0] || ''))
    segments.shift()

  const [section, ...rest] = segments
  if (!section)
    return true
  if (!(MARKETING_SECTIONS as readonly string[]).includes(section))
    return false
  return rest.length === 0 || (NESTED_SECTIONS.includes(section) && rest.length === 1)
}
