import type { Locale } from '@/lib/i18n'
import { $t } from '@/lib/i18n'

const iconSlot = 'inline-flex size-12 shrink-0 items-center justify-center rounded-xl border border-zinc-200/80 bg-zinc-50 text-2xl shadow-sm dark:border-zinc-700/80 dark:bg-zinc-900/80'

export function FeatureGrid({ locale }: { locale: Locale }) {
  const tr = $t(locale)

  const features = [
    {
      title: tr('features.items.multi_model.title'),
      body: tr('features.items.multi_model.body'),
      emoji: '🌐',
      tint: 'from-violet-500/25 to-fuchsia-500/20',
    },
    {
      title: tr('features.items.hotkeys.title'),
      body: tr('features.items.hotkeys.body'),
      emoji: '⌨️',
      tint: 'from-sky-500/25 to-cyan-400/20',
    },
    {
      title: tr('features.items.pasting.title'),
      body: tr('features.items.pasting.body'),
      emoji: '📋',
      tint: 'from-emerald-500/25 to-teal-400/20',
    },
    {
      title: tr('features.items.customizable.title'),
      body: tr('features.items.customizable.body'),
      emoji: '⚙️',
      tint: 'from-amber-500/25 to-orange-400/20',
    },
  ] as const

  const [primary, second, third, fourth] = features

  return (
    <section className="relative overflow-hidden border-y border-zinc-200 py-12 sm:py-16 lg:py-20 dark:border-zinc-800">
      <div
        className="pointer-events-none absolute inset-0 bg-[radial-gradient(ellipse_80%_50%_at_50%_-20%,rgba(120,119,198,0.15),transparent)] dark:bg-[radial-gradient(ellipse_80%_50%_at_50%_-20%,rgba(99,102,241,0.12),transparent)]"
        aria-hidden="true"
      />
      <div className="relative mx-auto max-w-5xl px-4 sm:px-6">
        <div className="mx-auto max-w-3xl text-center">
          <p className="text-xs font-semibold uppercase tracking-[0.2em] text-zinc-500 dark:text-zinc-400">
            {tr('features.tag')}
          </p>
          <h2 className="mt-3 text-2xl font-bold tracking-tight text-zinc-900 sm:text-3xl lg:text-4xl dark:text-zinc-50">
            {tr('features.title')}
          </h2>
          <p className="mt-3 text-pretty text-sm leading-relaxed text-zinc-600 sm:text-base dark:text-zinc-400">
            {tr('features.description')}
          </p>
        </div>

        <div className="mt-10 grid grid-cols-1 gap-4 sm:mt-12 sm:grid-cols-2 sm:gap-5 lg:mt-14 lg:grid-cols-12 lg:gap-5">
          <article className="group relative flex min-h-0 flex-col justify-between overflow-hidden rounded-2xl border border-zinc-200/80 bg-white/90 p-6 shadow-sm backdrop-blur-sm transition hover:border-zinc-300 hover:shadow-md dark:border-zinc-800 dark:bg-zinc-900/80 dark:hover:border-zinc-700 sm:col-span-2 lg:col-span-7 lg:row-span-2 lg:min-h-[260px] lg:p-8 xl:min-h-[280px]">
            <div
              className={`absolute -right-12 -top-12 h-40 w-40 rounded-full bg-gradient-to-br opacity-30 blur-3xl transition group-hover:opacity-40 dark:opacity-20 sm:-right-16 sm:-top-16 sm:h-48 sm:w-48 ${primary.tint}`}
              aria-hidden="true"
            />
            <div>
              <span className={iconSlot} role="img" aria-hidden="true">{primary.emoji}</span>
              <h3 className="mt-5 text-lg font-semibold tracking-tight text-zinc-900 sm:text-xl dark:text-zinc-50">
                {primary.title}
              </h3>
              <p className="mt-2 max-w-none text-sm leading-relaxed text-zinc-600 sm:mt-3 sm:max-w-md dark:text-zinc-400">
                {primary.body}
              </p>
            </div>
            <p className="mt-6 text-xs font-medium uppercase tracking-wider text-zinc-400 dark:text-zinc-500 lg:mt-8">
              {tr('features.primary.tag')}
            </p>
          </article>

          <article className="group relative overflow-hidden rounded-2xl border border-zinc-200/80 bg-white/90 p-5 shadow-sm backdrop-blur-sm transition hover:border-zinc-300 hover:shadow-md dark:border-zinc-800 dark:bg-zinc-900/80 dark:hover:border-zinc-700 sm:p-6 lg:col-span-5 lg:col-start-8 lg:row-start-1">
            <div
              className={`pointer-events-none absolute -right-8 -top-8 h-28 w-28 rounded-full bg-gradient-to-br opacity-25 blur-2xl dark:opacity-15 ${second.tint}`}
              aria-hidden="true"
            />
            <span className={`${iconSlot} relative`} role="img" aria-hidden="true">{second.emoji}</span>
            <h3 className="relative mt-4 text-base font-semibold text-zinc-900 sm:text-lg dark:text-zinc-50">
              {second.title}
            </h3>
            <p className="relative mt-2 text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">{second.body}</p>
          </article>

          <article className="group relative overflow-hidden rounded-2xl border border-zinc-200/80 bg-white/90 p-5 shadow-sm backdrop-blur-sm transition hover:border-zinc-300 hover:shadow-md dark:border-zinc-800 dark:bg-zinc-900/80 dark:hover:border-zinc-700 sm:p-6 lg:col-span-5 lg:col-start-8 lg:row-start-2">
            <div
              className={`pointer-events-none absolute -right-8 -top-8 h-28 w-28 rounded-full bg-gradient-to-br opacity-25 blur-2xl dark:opacity-15 ${third.tint}`}
              aria-hidden="true"
            />
            <span className={`${iconSlot} relative`} role="img" aria-hidden="true">{third.emoji}</span>
            <h3 className="relative mt-4 text-base font-semibold text-zinc-900 sm:text-lg dark:text-zinc-50">
              {third.title}
            </h3>
            <p className="relative mt-2 text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">{third.body}</p>
          </article>

          <article className="group relative overflow-hidden rounded-2xl border border-zinc-200/80 bg-white/90 p-5 shadow-sm backdrop-blur-sm transition hover:border-zinc-300 hover:shadow-md dark:border-zinc-800 dark:bg-zinc-900/80 dark:hover:border-zinc-700 sm:col-span-2 sm:p-6 lg:col-span-12 lg:flex lg:items-center lg:gap-8 lg:p-8">
            <div
              className={`pointer-events-none absolute -right-12 -top-12 h-36 w-36 rounded-full bg-gradient-to-br opacity-25 blur-2xl dark:opacity-15 ${fourth.tint}`}
              aria-hidden="true"
            />
            <span className={`${iconSlot} relative`} role="img" aria-hidden="true">{fourth.emoji}</span>
            <div className="relative mt-4 lg:mt-0">
              <h3 className="text-base font-semibold text-zinc-900 sm:text-lg dark:text-zinc-50">
                {fourth.title}
              </h3>
              <p className="mt-2 max-w-2xl text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">
                {fourth.body}
              </p>
            </div>
          </article>
        </div>
      </div>
    </section>
  )
}
