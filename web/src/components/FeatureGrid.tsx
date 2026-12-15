import type { Locale } from '@/lib/i18n'
import { $t } from '@/lib/i18n'

export function FeatureGrid({ locale }: { locale: Locale }) {
  const tr = $t(locale)

  return (
    <section className="border-b border-zinc-200/80 py-14 sm:py-20 dark:border-zinc-800/80">
      <div className="mx-auto max-w-6xl px-4 sm:px-6">
        <div className="text-center">
          <p className="text-xs font-bold uppercase tracking-[0.18em] text-zinc-500 dark:text-zinc-400">
            {tr('features.tag')}
          </p>
          <h2 className="mt-2.5 text-2xl font-bold tracking-tight text-zinc-900 sm:text-3xl dark:text-zinc-50">
            {tr('features.title')}
          </h2>
        </div>

        <div className="mt-10 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-12">
          {/* Card 1: Dual-mode Model Engine (Built-in Cloud + Custom Model only) */}
          <article className="flex flex-col justify-between gap-5 rounded-2xl border border-zinc-200 bg-white p-6 shadow-xs transition hover:border-zinc-300 sm:col-span-2 lg:col-span-7 dark:border-zinc-800 dark:bg-zinc-900 dark:hover:border-zinc-700">
            <div>
              <h3 className="text-base font-bold tracking-tight text-zinc-900 sm:text-lg dark:text-zinc-50">
                {tr('features.items.multi_model.title')}
              </h3>
              <p className="mt-1.5 text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">
                {tr('features.items.multi_model.body')}
              </p>
            </div>
            <div className="rounded-xl border border-zinc-200 bg-zinc-50 p-3 dark:border-zinc-800 dark:bg-zinc-950/60">
              <div className="flex flex-wrap gap-2">
                <span className="inline-flex items-center gap-1.5 rounded-md bg-zinc-900 px-2.5 py-1 font-mono text-xs font-semibold text-zinc-50 dark:bg-zinc-50 dark:text-zinc-950">
                  <span className="h-1.5 w-1.5 rounded-full bg-green-400 dark:bg-green-600" aria-hidden="true" />
                  {tr('features.items.multi_model.cloud')}
                </span>
                <span className="inline-flex items-center rounded-md border border-zinc-300 bg-white px-2.5 py-1 font-mono text-xs text-zinc-600 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-400">
                  {tr('features.items.multi_model.custom')}
                </span>
              </div>
            </div>
          </article>

          {/* Card 2: Global Hotkeys (Refine + Quick Pick) */}
          <article className="flex flex-col justify-between gap-5 rounded-2xl border border-zinc-200 bg-white p-6 shadow-xs transition hover:border-zinc-300 lg:col-span-5 dark:border-zinc-800 dark:bg-zinc-900 dark:hover:border-zinc-700">
            <div>
              <h3 className="text-base font-bold tracking-tight text-zinc-900 sm:text-lg dark:text-zinc-50">
                {tr('features.items.hotkeys.title')}
              </h3>
              <p className="mt-1.5 text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">
                {tr('features.items.hotkeys.body')}
              </p>
            </div>
            <div className="grid grid-cols-2 gap-2.5 rounded-xl border border-zinc-200 bg-zinc-50 p-3 dark:border-zinc-800 dark:bg-zinc-950/60">
              <div className="flex flex-col items-center gap-1.5">
                <div className="inline-flex items-center gap-1" aria-label="Shift Command X">
                  {['⇧', '⌘', 'X'].map(key => (
                    <kbd
                      key={key}
                      className="inline-flex min-w-6 items-center justify-center rounded-md border border-zinc-300 bg-white px-1.5 py-0.5 font-mono text-xs font-bold text-zinc-900 shadow-[inset_0_-1px_0_rgba(0,0,0,0.12)] dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100 dark:shadow-[inset_0_-1px_0_rgba(255,255,255,0.08)]"
                    >
                      {key}
                    </kbd>
                  ))}
                </div>
                <span className="text-[11px] font-medium text-zinc-500 dark:text-zinc-400">
                  {tr('features.items.hotkeys.refine')}
                </span>
              </div>
              <div className="flex flex-col items-center gap-1.5 border-l border-zinc-200 pl-2.5 dark:border-zinc-800">
                <div className="inline-flex items-center gap-1" aria-label="Shift Command Slash">
                  {['⇧', '⌘', '/'].map(key => (
                    <kbd
                      key={key}
                      className="inline-flex min-w-6 items-center justify-center rounded-md border border-zinc-300 bg-white px-1.5 py-0.5 font-mono text-xs font-bold text-zinc-900 shadow-[inset_0_-1px_0_rgba(0,0,0,0.12)] dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100 dark:shadow-[inset_0_-1px_0_rgba(255,255,255,0.08)]"
                    >
                      {key}
                    </kbd>
                  ))}
                </div>
                <span className="text-[11px] font-medium text-zinc-500 dark:text-zinc-400">
                  {tr('features.items.hotkeys.quick_pick')}
                </span>
              </div>
            </div>
          </article>

          {/* Card 3: Native Seamless Pasting */}
          <article className="flex flex-col justify-between gap-5 rounded-2xl border border-zinc-200 bg-white p-6 shadow-xs transition hover:border-zinc-300 lg:col-span-5 dark:border-zinc-800 dark:bg-zinc-900 dark:hover:border-zinc-700">
            <div>
              <h3 className="text-base font-bold tracking-tight text-zinc-900 sm:text-lg dark:text-zinc-50">
                {tr('features.items.pasting.title')}
              </h3>
              <p className="mt-1.5 text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">
                {tr('features.items.pasting.body')}
              </p>
            </div>
            <div className="rounded-xl border border-zinc-200 bg-zinc-50 px-3.5 py-2.5 dark:border-zinc-800 dark:bg-zinc-950/60">
              <p className="font-mono text-xs text-zinc-400 line-through dark:text-zinc-500">
                {tr('features.items.pasting.before')}
              </p>
              <p className="mt-1 text-xs font-semibold text-zinc-900 dark:text-zinc-100">
                {tr('features.items.pasting.after')}
              </p>
            </div>
          </article>

          {/* Card 4: Highly Tailorable · Custom Slash Commands */}
          <article className="flex flex-col justify-between gap-5 rounded-2xl border border-zinc-200 bg-white p-6 shadow-xs transition hover:border-zinc-300 sm:col-span-2 lg:col-span-7 dark:border-zinc-800 dark:bg-zinc-900 dark:hover:border-zinc-700">
            <div>
              <h3 className="text-base font-bold tracking-tight text-zinc-900 sm:text-lg dark:text-zinc-50">
                {tr('features.items.customizable.title')}
              </h3>
              <p className="mt-1.5 text-sm leading-relaxed text-zinc-600 dark:text-zinc-400">
                {tr('features.items.customizable.body')}
              </p>
            </div>
            <div className="rounded-xl border border-zinc-200 bg-zinc-50 p-3 dark:border-zinc-800 dark:bg-zinc-950/60">
              <div className="flex flex-wrap gap-2">
                <span className="rounded-md bg-zinc-900 px-2.5 py-1 font-mono text-xs font-semibold text-zinc-50 dark:bg-zinc-50 dark:text-zinc-950">
                  {tr('features.items.customizable.cmd_p')}
                </span>
                <span className="rounded-md border border-zinc-300 bg-white px-2.5 py-1 font-mono text-xs text-zinc-600 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-400">
                  {tr('features.items.customizable.cmd_jp')}
                </span>
                <span className="rounded-md border border-zinc-300 bg-white px-2.5 py-1 font-mono text-xs text-zinc-600 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-400">
                  {tr('features.items.customizable.cmd_fix')}
                </span>
                <span className="hidden rounded-md border border-zinc-300 bg-white px-2.5 py-1 font-mono text-xs text-zinc-600 sm:inline-block dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-400">
                  {tr('features.items.customizable.cmd_s')}
                </span>
                <span className="rounded-md border border-dashed border-zinc-400 bg-transparent px-2.5 py-1 font-mono text-xs text-zinc-500 dark:border-zinc-600 dark:text-zinc-400">
                  {tr('features.items.customizable.cmd_custom')}
                </span>
              </div>
            </div>
          </article>
        </div>
      </div>
    </section>
  )
}
