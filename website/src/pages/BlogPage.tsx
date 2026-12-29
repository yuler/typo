import type { Locale } from '@/lib/i18n'
import { MDXProvider } from '@mdx-js/react'
import { mdxComponents } from '@/components/mdx'
import { getBlogPostBySlug, getLocalizedBlogPosts } from '@/lib/content'
import { $t, formatDateLong, getLocalizedPath } from '@/lib/i18n'
import { Link } from '@/lib/router'

export function BlogPage({ locale, slug }: { locale: Locale, slug?: string }) {
  const tr = $t(locale)

  if (slug) {
    const post = getBlogPostBySlug(slug, locale)
    if (!post) {
      return (
        <main className="mx-auto max-w-3xl px-4 py-16 sm:px-6">
          <p className="text-zinc-600 dark:text-zinc-400">{tr('page.blog.empty_label')}</p>
        </main>
      )
    }

    return (
      <main className="mx-auto max-w-3xl px-4 py-14 sm:px-6 sm:py-16">
        <div className="mb-8">
          <Link
            href={getLocalizedPath('/blog', locale)}
            className="text-sm text-zinc-500 transition hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100"
          >
            ←
            {' '}
            {tr('header.nav.blog')}
          </Link>
        </div>
        <article>
          <header className="mb-8 border-b border-zinc-200 pb-6 dark:border-zinc-800">
            <time className="text-xs font-medium text-zinc-500 dark:text-zinc-400">
              {formatDateLong(post.pubDate, locale)}
            </time>
            <h1 className="mt-2 text-3xl font-bold tracking-tight text-zinc-900 sm:text-4xl dark:text-zinc-50">
              {post.title}
            </h1>
            {post.description && (
              <p className="mt-3 text-base text-zinc-600 dark:text-zinc-400">
                {post.description}
              </p>
            )}
          </header>
          <div className="mdx-prose prose prose-zinc max-w-none dark:prose-invert">
            <MDXProvider components={mdxComponents}>
              <post.Component components={mdxComponents} />
            </MDXProvider>
          </div>
        </article>
      </main>
    )
  }

  const posts = getLocalizedBlogPosts(locale)

  return (
    <main className="mx-auto max-w-5xl px-4 py-16 sm:px-6 sm:py-20">
      <div className="max-w-2xl">
        <p className="text-xs font-semibold uppercase tracking-[0.2em] text-zinc-500 dark:text-zinc-400">
          {tr('page.blog.tag')}
        </p>
        <h1 className="mt-3 text-3xl font-bold tracking-tight text-zinc-900 sm:text-4xl dark:text-zinc-50">
          {tr('page.blog.heading')}
        </h1>
        <p className="mt-3 text-base text-zinc-600 dark:text-zinc-400">
          {tr('page.blog.hero_p')}
        </p>
        <div className="mt-6 flex flex-wrap gap-4 text-sm">
          <a
            href="https://github.com/yuler/typo"
            target="_blank"
            rel="noreferrer"
            className="font-medium text-zinc-900 underline decoration-zinc-300 underline-offset-4 hover:decoration-zinc-500 dark:text-zinc-100 dark:decoration-zinc-600"
          >
            {tr('page.blog.github_label')}
          </a>
          <Link
            href={getLocalizedPath('/docs', locale)}
            className="font-medium text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100"
          >
            {tr('page.blog.docs_label')}
          </Link>
        </div>
      </div>

      {posts.length === 0
        ? (
            <p className="mt-12 text-sm text-zinc-500 dark:text-zinc-400">{tr('page.blog.empty_label')}</p>
          )
        : (
            <div className="mt-12 grid grid-cols-1 gap-6 md:grid-cols-2">
              {posts.map(post => (
                <Link
                  key={post.slug}
                  href={getLocalizedPath(`/blog/${post.slug}`, locale)}
                  className="group flex flex-col justify-between rounded-2xl border border-zinc-200 bg-white p-6 shadow-xs transition hover:border-zinc-300 hover:shadow-md dark:border-zinc-800 dark:bg-zinc-900/70 dark:hover:border-zinc-700"
                >
                  <div>
                    <time className="text-xs font-medium text-zinc-500 dark:text-zinc-400">
                      {formatDateLong(post.pubDate, locale)}
                    </time>
                    <h2 className="mt-2 text-lg font-semibold text-zinc-900 group-hover:text-zinc-700 dark:text-zinc-50 dark:group-hover:text-zinc-200">
                      {post.title}
                    </h2>
                    {post.description && (
                      <p className="mt-2 text-sm text-zinc-600 dark:text-zinc-400">
                        {post.description}
                      </p>
                    )}
                  </div>
                  <span className="mt-6 text-xs font-medium text-zinc-500 group-hover:text-zinc-900 dark:text-zinc-400 dark:group-hover:text-zinc-100">
                    {tr('page.blog.card.read_label')}
                    {' '}
                    →
                  </span>
                </Link>
              ))}
            </div>
          )}
    </main>
  )
}
