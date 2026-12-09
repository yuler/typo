import type { Locale } from '@/lib/i18n'
import { MDXProvider } from '@mdx-js/react'
import { mdxComponents } from '@/components/mdx'
import { getDocBySlug, getDocOverview, getLocalizedDocs } from '@/lib/content'
import { $t, getLocalizedPath } from '@/lib/i18n'
import { Link } from '@/lib/router'

export function DocsPage({ locale, slug }: { locale: Locale, slug?: string }) {
  const tr = $t(locale)
  const docs = getLocalizedDocs(locale)
  const overview = getDocOverview(locale)
  const currentDoc = slug ? getDocBySlug(slug, locale) : undefined
  const activeSlug = slug || ''

  const navItems = [
    { slug: '', label: tr('docs.nav.overview'), href: getLocalizedPath('/docs', locale) },
    ...docs.map(doc => ({
      slug: doc.slug,
      label: doc.title,
      href: getLocalizedPath(`/docs/${doc.slug}`, locale),
    })),
  ]

  return (
    <div className="mx-auto max-w-5xl px-4 py-10 sm:px-6 lg:py-12">
      {/* Mobile horizontal nav */}
      <nav aria-label={tr('docs.mobile_nav_aria')} className="mb-8 flex gap-2 overflow-x-auto pb-2 lg:hidden no-scrollbar">
        {navItems.map((item) => {
          const isActive = item.slug === activeSlug
          return (
            <Link
              key={item.href}
              href={item.href}
              className={`shrink-0 rounded-lg px-3 py-1.5 text-sm font-medium transition-colors ${
                isActive
                  ? 'bg-zinc-900 text-white dark:bg-zinc-100 dark:text-zinc-900'
                  : 'border border-zinc-200 bg-white text-zinc-600 hover:text-zinc-900 dark:border-zinc-800 dark:bg-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
              }`}
            >
              {item.label}
            </Link>
          )
        })}
      </nav>

      <div className="lg:grid lg:grid-cols-[220px_minmax(0,1fr)] lg:gap-10">
        {/* Desktop sidebar */}
        <aside className="hidden lg:block">
          <nav aria-label={tr('docs.nav_aria')} className="sticky top-24 space-y-1">
            {navItems.map((item) => {
              const isActive = item.slug === activeSlug
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  className={`block rounded-lg px-3 py-2 text-sm transition-colors ${
                    isActive
                      ? 'bg-zinc-200/80 font-semibold text-zinc-900 dark:bg-zinc-800 dark:text-zinc-50'
                      : 'text-zinc-600 hover:bg-zinc-100 hover:text-zinc-900 dark:text-zinc-400 dark:hover:bg-zinc-800/60 dark:hover:text-zinc-100'
                  }`}
                >
                  {item.label}
                </Link>
              )
            })}
          </nav>
        </aside>

        {/* Main content */}
        <main className="min-w-0">
          {slug && currentDoc
            ? (
                <article>
                  <header className="mb-8 border-b border-zinc-200 pb-6 dark:border-zinc-800">
                    <h1 className="text-3xl font-bold tracking-tight text-zinc-900 dark:text-zinc-50">
                      {currentDoc.title}
                    </h1>
                    {currentDoc.description && (
                      <p className="mt-2 text-base text-zinc-600 dark:text-zinc-400">
                        {currentDoc.description}
                      </p>
                    )}
                  </header>
                  <div className="mdx-prose prose prose-zinc max-w-none dark:prose-invert">
                    <MDXProvider components={mdxComponents}>
                      <currentDoc.Component components={mdxComponents} />
                    </MDXProvider>
                  </div>
                </article>
              )
            : (
                <div>
                  <header className="mb-8">
                    <h1 className="text-3xl font-bold tracking-tight text-zinc-900 dark:text-zinc-50">
                      {tr('page.docs.heading')}
                    </h1>
                    <p className="mt-2 text-base text-zinc-600 dark:text-zinc-400">
                      {tr('page.docs.p')}
                    </p>
                  </header>

                  {overview && (
                    <div className="mdx-prose prose prose-zinc mb-10 max-w-none dark:prose-invert">
                      <MDXProvider components={mdxComponents}>
                        <overview.Component components={mdxComponents} />
                      </MDXProvider>
                    </div>
                  )}

                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    {docs.map(doc => (
                      <Link
                        key={doc.slug}
                        href={getLocalizedPath(`/docs/${doc.slug}`, locale)}
                        className="group flex flex-col justify-between rounded-2xl border border-zinc-200 bg-white p-5 shadow-xs transition hover:border-zinc-300 hover:shadow-md dark:border-zinc-800 dark:bg-zinc-900/70 dark:hover:border-zinc-700"
                      >
                        <div>
                          <h2 className="text-base font-semibold text-zinc-900 group-hover:text-zinc-700 dark:text-zinc-50 dark:group-hover:text-zinc-200">
                            {doc.title}
                          </h2>
                          {doc.description && (
                            <p className="mt-1.5 text-sm text-zinc-600 dark:text-zinc-400">
                              {doc.description}
                            </p>
                          )}
                        </div>
                        <span className="mt-4 text-xs font-medium text-zinc-500 group-hover:text-zinc-900 dark:text-zinc-400 dark:group-hover:text-zinc-100">
                          {tr('page.docs.card.read_label')}
                          {' '}
                          →
                        </span>
                      </Link>
                    ))}
                  </div>
                </div>
              )}
        </main>
      </div>
    </div>
  )
}
