import type { Locale } from '@/lib/i18n'
import gonghuiAvatar from '@/assets/testimonials/gonghui.png'
import jianwuAvatar from '@/assets/testimonials/jianwu.png'
import yulerAvatar from '@/assets/testimonials/yuler.png'
import { $t, getLocalizedPath } from '@/lib/i18n'
import { Link } from '@/lib/router'

export function Testimonials({ locale }: { locale: Locale }) {
  const tr = $t(locale)

  const items = [
    {
      quote: tr('testimonials.quote.yuler'),
      name: 'Yuler',
      role: tr('testimonials.role.creator'),
      image: yulerAvatar,
    },
    {
      quote: tr('testimonials.quote.jianwu'),
      name: 'JianWu',
      role: tr('testimonials.role.co_founder'),
      image: jianwuAvatar,
    },
    {
      quote: tr('testimonials.quote.gonghui'),
      name: 'GongHui',
      role: tr('testimonials.role.co_founder'),
      image: gonghuiAvatar,
    },
  ]

  const parts = tr('testimonials.description', {
    download: '__DOWNLOAD__',
    docs: '__DOCS__',
  }).split(/(__DOWNLOAD__|__DOCS__)/)

  return (
    <section className="w-full py-16">
      <div className="mx-auto max-w-5xl px-4 text-center sm:px-6">
        <p className="text-xs font-semibold uppercase tracking-[0.2em] text-zinc-500 dark:text-zinc-400">
          {tr('testimonials.tag')}
        </p>
        <h2 className="mt-3 text-2xl font-bold tracking-tight text-zinc-900 sm:text-3xl dark:text-zinc-50">
          {tr('testimonials.title')}
        </h2>
        <p className="mx-auto mt-3 max-w-2xl text-sm text-zinc-600 dark:text-zinc-400">
          {parts.map((part, idx) => {
            if (part === '__DOWNLOAD__') {
              return (
                <Link
                  key={idx}
                  href={getLocalizedPath('/releases', locale)}
                  className="font-medium text-zinc-900 underline decoration-zinc-300 underline-offset-2 transition hover:decoration-zinc-500 dark:text-zinc-100 dark:decoration-zinc-600 dark:hover:decoration-zinc-400"
                >
                  {tr('testimonials.download')}
                </Link>
              )
            }
            if (part === '__DOCS__') {
              return (
                <Link
                  key={idx}
                  href={getLocalizedPath('/docs/quickstart', locale)}
                  className="font-medium text-zinc-900 underline decoration-zinc-300 underline-offset-2 transition hover:decoration-zinc-500 dark:text-zinc-100 dark:decoration-zinc-600 dark:hover:decoration-zinc-400"
                >
                  {tr('testimonials.docs')}
                </Link>
              )
            }
            return <span key={idx}>{part}</span>
          })}
        </p>
      </div>

      <div className="mx-auto mt-10 max-w-6xl px-4 sm:mt-12 sm:px-6" role="region" aria-label="Testimonials">
        <ul className="grid grid-cols-1 gap-6 md:grid-cols-2 md:items-stretch md:gap-8 lg:grid-cols-3 lg:gap-6">
          {items.map(({ quote, name, role, image }) => (
            <li key={name} className="flex min-h-0 w-full">
              <div className="flex h-full min-h-[11rem] w-full flex-col rounded-xl border border-zinc-200 bg-zinc-50/90 p-4 shadow-sm dark:border-zinc-800 dark:bg-zinc-800/60 sm:min-h-[12rem] sm:p-5">
                <blockquote className="flex flex-1 flex-col">
                  <span className="text-2xl leading-none text-zinc-300 dark:text-zinc-600" aria-hidden="true">
                    &ldquo;
                  </span>
                  <p className="mt-1.5 flex-1 text-sm leading-relaxed text-zinc-700 dark:text-zinc-300">{quote}</p>
                  <footer className="mt-4 flex items-center gap-2.5 border-t border-zinc-200/80 pt-3 dark:border-zinc-800/80">
                    <img
                      src={image}
                      alt={name}
                      width={36}
                      height={36}
                      loading="lazy"
                      decoding="async"
                      className="h-9 w-9 shrink-0 rounded-full object-cover ring-1 ring-zinc-200/90 dark:ring-zinc-700/90"
                    />
                    <div>
                      <cite className="text-sm font-semibold not-italic text-zinc-900 dark:text-zinc-50">{name}</cite>
                      <p className="text-xs text-zinc-500 dark:text-zinc-400">{role}</p>
                    </div>
                  </footer>
                </blockquote>
              </div>
            </li>
          ))}
        </ul>
      </div>
    </section>
  )
}
