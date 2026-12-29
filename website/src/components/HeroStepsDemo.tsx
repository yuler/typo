import type { Locale } from '@/lib/i18n'
import { useEffect, useState } from 'react'
import { $t } from '@/lib/i18n'

type Scenario = 'chat' | 'pick'

const STEP_DURATION_MS = 2600

export function HeroStepsDemo({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const [scenario, setScenario] = useState<Scenario>('chat')
  const [step, setStep] = useState(0)
  const [paused, setPaused] = useState(false)

  const totalSteps = scenario === 'chat' ? 3 : 4

  useEffect(() => {
    if (typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches)
      setPaused(true)
  }, [])

  useEffect(() => {
    if (paused)
      return

    const id = window.setTimeout(() => {
      if (step + 1 < totalSteps) {
        setStep(step + 1)
      }
      else {
        // Seamlessly hand off from WeChat Refine -> Quick Pick -> WeChat Refine
        setScenario(prev => (prev === 'chat' ? 'pick' : 'chat'))
        setStep(0)
      }
    }, STEP_DURATION_MS)
    return () => window.clearTimeout(id)
  }, [paused, scenario, step, totalSteps])

  function selectScenario(next: Scenario) {
    setScenario(next)
    setStep(0)
  }

  // Dynamic Island Notch state
  const notchState: 'idle' | 'working' | 'done' = scenario === 'chat'
    ? (step === 1 ? 'working' : step === 2 ? 'done' : 'idle')
    : (step === 2 ? 'working' : step === 3 ? 'done' : 'idle')

  const notchLabel = notchState === 'working'
    ? tr('hero.steps.notch_processing')
    : notchState === 'done'
      ? (scenario === 'chat' ? tr('hero.steps.notch_replaced') : tr('hero.steps.notch_done'))
      : tr('hero.steps.notch_ready')

  const footerHint = scenario === 'chat'
    ? [tr('hero.steps.chat_hint_select'), tr('hero.steps.chat_hint_processing'), tr('hero.steps.chat_hint_done')][step]
    : [
        tr('hero.steps.pick_hint_select'),
        tr('hero.steps.pick_hint_prompt'),
        tr('hero.steps.pick_hint_processing'),
        tr('hero.steps.pick_hint_result'),
      ][step]

  return (
    <div className="w-full">
      {/* Top 2-scenario switcher + Play/Pause button */}
      <div className="mb-3 flex items-center justify-between gap-2">
        <div
          role="tablist"
          aria-label="Interactive macOS scenarios"
          className="inline-flex min-w-0 flex-1 flex-nowrap gap-1 rounded-xl border border-zinc-200 bg-white/85 p-1 backdrop-blur-sm sm:flex-none dark:border-zinc-800 dark:bg-zinc-900/85"
        >
          <button
            type="button"
            role="tab"
            aria-selected={scenario === 'chat'}
            onClick={() => selectScenario('chat')}
            className={`flex-1 cursor-pointer truncate whitespace-nowrap rounded-lg px-3 py-1.5 text-xs font-semibold transition sm:flex-none ${
              scenario === 'chat'
                ? 'bg-zinc-900 text-zinc-50 shadow-xs dark:bg-zinc-50 dark:text-zinc-950'
                : 'text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
            }`}
          >
            {tr('hero.steps.tab_chat')}
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={scenario === 'pick'}
            onClick={() => selectScenario('pick')}
            className={`flex-1 cursor-pointer truncate whitespace-nowrap rounded-lg px-3 py-1.5 text-xs font-semibold transition sm:flex-none ${
              scenario === 'pick'
                ? 'bg-zinc-900 text-zinc-50 shadow-xs dark:bg-zinc-50 dark:text-zinc-950'
                : 'text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
            }`}
          >
            {tr('hero.steps.tab_pick')}
          </button>
        </div>

        <button
          type="button"
          onClick={() => setPaused(prev => !prev)}
          aria-pressed={paused}
          aria-label={paused ? tr('hero.stage.resume') : tr('hero.stage.pause')}
          className="inline-flex h-8 shrink-0 cursor-pointer items-center gap-1.5 rounded-xl border border-zinc-200 bg-white/90 px-3 text-xs font-semibold text-zinc-700 shadow-2xs transition hover:bg-white hover:text-zinc-900 dark:border-zinc-800 dark:bg-zinc-900/90 dark:text-zinc-300 dark:hover:bg-zinc-900 dark:hover:text-zinc-50"
        >
          {paused
            ? (
                <>
                  <svg viewBox="0 0 24 24" width="11" height="11" fill="currentColor" aria-hidden="true">
                    <path d="M8 5.14v13.72a1 1 0 0 0 1.52.85l10.92-6.86a1 1 0 0 0 0-1.7L9.52 4.29A1 1 0 0 0 8 5.14z" />
                  </svg>
                  <span className="hidden sm:inline">{tr('hero.stage.resume')}</span>
                </>
              )
            : (
                <>
                  <svg viewBox="0 0 24 24" width="11" height="11" fill="currentColor" aria-hidden="true">
                    <rect x="6" y="4" width="4" height="16" rx="1" />
                    <rect x="14" y="4" width="4" height="16" rx="1" />
                  </svg>
                  <span className="hidden sm:inline">{tr('hero.stage.pause')}</span>
                </>
              )}
        </button>
      </div>

      {/* Notched macOS Desktop Frame */}
      <div className="relative overflow-hidden rounded-2xl border border-zinc-300/90 bg-gradient-to-b from-zinc-200/80 via-zinc-100 to-zinc-200/70 shadow-2xl dark:border-zinc-700/80 dark:from-zinc-900 dark:via-zinc-950 dark:to-zinc-900">
        {/* macOS Top Menu Bar + Physical Black Dynamic Island Notch */}
        <div className="relative z-20 flex h-8 items-center justify-between bg-zinc-900/90 px-3.5 text-[11px] text-zinc-200 backdrop-blur-md">
          <div className="flex items-center gap-2.5">
            <svg width="11" height="13" viewBox="0 0 170 170" fill="currentColor" aria-hidden="true">
              <path d="M150.37 130.25c-2.45 5.66-5.35 10.87-8.71 15.66-4.58 6.53-8.33 11.05-11.22 13.56-4.48 4.12-9.28 6.23-14.42 6.35-3.69 0-8.14-1.05-13.32-3.18-5.19-2.12-9.97-3.17-14.34-3.17-4.58 0-9.49 1.05-14.75 3.17-5.26 2.13-9.5 3.24-12.74 3.35-4.35.13-9.13-1.9-14.34-6.08-3.69-3.03-7.61-7.82-11.77-14.37-5.03-7.88-9.13-16.95-12.31-27.22-3.18-10.27-4.77-20.13-4.77-29.59 0-11.16 2.79-20.51 8.38-28.05 5.59-7.54 12.69-11.43 21.3-11.67 4.24 0 9.66 1.38 16.26 4.13 6.59 2.75 10.83 4.15 12.71 4.19 1.45 0 6.19-1.63 14.21-4.88 8.01-3.25 14.78-4.6 20.3-4.06 15.01 1.21 26.29 7.13 33.83 17.78-13.43 8.14-20.03 19.55-19.81 34.23.22 11.43 4.28 20.94 12.19 28.53 3.63 3.45 7.77 6.12 12.42 8.01-1 2.91-2.06 5.69-3.19 8.35zM119.22 31.01c0 8.89-3.25 17.19-9.73 24.87-7.82 9.13-17.29 14.41-27.57 13.57-.13-1.08-.2-2.21-.2-3.41 0-8.54 3.71-17.67 11.14-25.56 3.55-3.82 8.06-6.99 13.54-9.51 5.47-2.51 10.64-3.9 15.51-4.16.18 1.43.27 2.83.27 4.2z" />
            </svg>
            <span className="font-semibold text-white">{scenario === 'chat' ? 'WeChat' : 'Safari'}</span>
          </div>

          <div className="flex items-center gap-2 text-[10px] text-zinc-300">
            <span className="inline-flex h-4 w-4 items-center justify-center rounded border border-white/70 text-[9px] font-extrabold text-white">
              T
            </span>
            <span className="font-mono tabular-nums">10:24</span>
          </div>

          {/* Black Dynamic Island Notch growing from top edge */}
          <div className="pointer-events-none absolute left-1/2 top-0 z-30 -translate-x-1/2">
            <div
              className={`overflow-hidden rounded-b-2xl bg-black text-white shadow-xl transition-all duration-300 ${
                notchState === 'idle'
                  ? 'w-28 px-3 py-1.5'
                  : notchState === 'working'
                    ? 'w-56 px-3.5 pb-2.5 pt-2'
                    : 'w-48 px-3.5 py-2'
              }`}
            >
              {notchState === 'idle' && (
                <div className="flex items-center justify-center gap-1.5 text-[10px] font-medium text-zinc-400">
                  <span className="h-1.5 w-1.5 rounded-full bg-green-400" />
                  <span>
                    typo ·
                    {notchLabel}
                  </span>
                </div>
              )}

              {notchState === 'working' && (
                <div className="space-y-1.5">
                  <div className="flex items-center justify-between gap-2 text-[11px] font-semibold">
                    <span className="inline-flex items-center gap-1.5">
                      <svg
                        className="h-3 w-3 animate-spin text-blue-400"
                        viewBox="0 0 24 24"
                        fill="none"
                        stroke="currentColor"
                        strokeWidth="3"
                        strokeLinecap="round"
                        aria-hidden="true"
                      >
                        <circle cx="12" cy="12" r="9" className="opacity-25" />
                        <path d="M21 12a9 9 0 0 1-9 9" />
                      </svg>
                      <span>{notchLabel}</span>
                    </span>
                    <span className="font-mono text-[10px] font-normal text-zinc-400 tabular-nums">
                      {scenario === 'chat' ? '0.9s' : '1.1s'}
                    </span>
                  </div>
                  <div className="h-1 w-full overflow-hidden rounded-full bg-white/15">
                    <div className="notch-indeterminate h-full w-2/5 rounded-full bg-blue-400" />
                  </div>
                </div>
              )}

              {notchState === 'done' && (
                <div className="flex items-center justify-center gap-1.5 text-[11px] font-semibold text-white">
                  <svg viewBox="0 0 24 24" width="13" height="13" fill="none" stroke="#4ade80" strokeWidth="2.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <path d="M20 6 9 17l-5-5" />
                  </svg>
                  <span>{notchLabel}</span>
                </div>
              )}
            </div>
          </div>
        </div>

        {/* macOS Desktop Workspace */}
        <div className="relative min-h-[340px] p-4 pt-9 sm:min-h-[355px] sm:p-5 sm:pt-10">
          {scenario === 'chat'
            ? (
                /* Scenario 1: WeChat Desktop Window + ⇧⌘X In-place Refine */
                <div className="mx-auto overflow-hidden rounded-xl border border-zinc-200/90 bg-white shadow-lg dark:border-zinc-800 dark:bg-zinc-900">
                  {/* WeChat Titlebar */}
                  <div className="flex items-center justify-between border-b border-zinc-200/80 bg-zinc-50 px-3 py-2 dark:border-zinc-800 dark:bg-zinc-950/70">
                    <div className="flex items-center gap-1.5" aria-hidden="true">
                      <span className="h-2.5 w-2.5 rounded-full bg-[#ff5f57]" />
                      <span className="h-2.5 w-2.5 rounded-full bg-[#febc2e]" />
                      <span className="h-2.5 w-2.5 rounded-full bg-[#28c840]" />
                    </div>
                    <span className="text-xs font-semibold text-zinc-700 dark:text-zinc-300">
                      {tr('hero.steps.chat_contact')}
                    </span>
                    <span className="w-10" aria-hidden="true" />
                  </div>

                  {/* Chat Messages */}
                  <div className="space-y-3 bg-zinc-50/70 px-4 py-4 dark:bg-zinc-950/40">
                    <div className="flex items-start gap-2.5">
                      <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md bg-zinc-200 text-xs font-bold text-zinc-700 dark:bg-zinc-800 dark:text-zinc-200">
                        PM
                      </span>
                      <div className="rounded-xl rounded-tl-xs border border-zinc-200/80 bg-white px-3 py-2 text-xs text-zinc-700 shadow-2xs dark:border-zinc-800 dark:bg-zinc-900 dark:text-zinc-300">
                        {tr('hero.steps.chat_incoming')}
                      </div>
                    </div>
                  </div>

                  {/* WeChat Input Composer */}
                  <div className="border-t border-zinc-200/80 bg-white p-3.5 dark:border-zinc-800 dark:bg-zinc-900">
                    <div className="min-h-[68px] text-sm leading-relaxed">
                      {step < 2
                        ? (
                            <span className="rounded bg-blue-500/15 px-1 py-0.5 text-zinc-900 ring-1 ring-blue-500/35 dark:bg-blue-400/20 dark:text-zinc-50 dark:ring-blue-400/35">
                              {tr('hero.steps.chat_draft')}
                            </span>
                          )
                        : (
                            <span className="rounded bg-green-500/15 px-1 py-0.5 font-medium text-zinc-900 ring-1 ring-green-500/35 dark:bg-green-400/15 dark:text-zinc-50 dark:ring-green-400/35">
                              {tr('hero.steps.chat_polished')}
                            </span>
                          )}
                    </div>

                    <div className="mt-2.5 flex items-center justify-between">
                      <div className="inline-flex items-center gap-1 font-mono text-[10px]">
                        {['⇧', '⌘', 'X'].map(k => (
                          <kbd
                            key={k}
                            className={`rounded border px-1.5 py-0.5 font-bold transition ${
                              step === 1
                                ? 'border-blue-500 bg-blue-500 text-white'
                                : 'border-zinc-300 bg-zinc-50 text-zinc-700 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-200'
                            }`}
                          >
                            {k}
                          </kbd>
                        ))}
                      </div>
                      <span className="rounded-md bg-zinc-900 px-3 py-1 text-[11px] font-semibold text-zinc-50 dark:bg-zinc-100 dark:text-zinc-950">
                        Send
                      </span>
                    </div>
                  </div>
                </div>
              )
            : (
                /* Scenario 2: Select Unfamiliar English -> Compact Quick Pick anchored right below selection caret -> Notch -> Result Popover */
                <div className="relative mx-auto">
                  {/* Background Browser / Article Window */}
                  <div className="min-h-[260px] overflow-hidden rounded-xl border border-zinc-200/90 bg-white shadow-lg dark:border-zinc-800 dark:bg-zinc-900">
                    <div className="flex items-center justify-between border-b border-zinc-200/80 bg-zinc-50 px-3 py-2 dark:border-zinc-800 dark:bg-zinc-950/70">
                      <div className="flex items-center gap-1.5" aria-hidden="true">
                        <span className="h-2.5 w-2.5 rounded-full bg-[#ff5f57]" />
                        <span className="h-2.5 w-2.5 rounded-full bg-[#febc2e]" />
                        <span className="h-2.5 w-2.5 rounded-full bg-[#28c840]" />
                      </div>
                      <span className="text-xs font-medium text-zinc-500 dark:text-zinc-400">
                        {tr('hero.steps.pick_doc_title')}
                      </span>
                      <span className="w-10" aria-hidden="true" />
                    </div>
                    <div className="p-4 text-xs leading-relaxed text-zinc-600 sm:text-sm dark:text-zinc-400">
                      <p>
                        <span>{tr('hero.steps.pick_sentence_prefix')}</span>
                        <span className="relative inline rounded bg-blue-500/18 px-1 py-0.5 font-medium text-zinc-900 ring-1 ring-blue-500/35 dark:bg-blue-400/20 dark:text-zinc-50">
                          {tr('hero.steps.pick_selected')}
                        </span>
                        <span>{tr('hero.steps.pick_sentence_suffix')}</span>
                      </p>
                      <p className="mt-3 text-zinc-400/75 dark:text-zinc-600">
                        Each request carries a deterministic key so retries never duplicate side effects.
                      </p>
                    </div>
                  </div>

                  {/* Step 0: Floating shortcut hint near selection */}
                  {step === 0 && (
                    <div className="absolute left-6 top-[92px] z-20 inline-flex items-center gap-2 rounded-xl border border-zinc-200/90 bg-white/95 px-3 py-2 text-xs text-zinc-600 shadow-lg backdrop-blur-md sm:left-16 dark:border-zinc-700 dark:bg-zinc-900/95 dark:text-zinc-300">
                      <span className="font-medium">Quick Pick</span>
                      <div className="inline-flex items-center gap-1 font-mono">
                        {['⇧', '⌘', '/'].map(k => (
                          <kbd
                            key={k}
                            className="rounded border border-zinc-300 bg-zinc-50 px-1.5 py-0.5 text-[10px] font-bold text-zinc-900 dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-100"
                          >
                            {k}
                          </kbd>
                        ))}
                      </div>
                    </div>
                  )}

                  {/* Step 1 & 2: Compact macOS Quick Pick Popover anchored at selection caret (faithful to Screenshot 1) */}
                  {(step === 1 || step === 2) && (
                    <div className="absolute left-4 top-[84px] z-20 w-[min(336px,calc(100%-2rem))] overflow-hidden rounded-2xl border border-zinc-200/90 bg-white/95 shadow-2xl backdrop-blur-md sm:left-14 dark:border-zinc-700/90 dark:bg-zinc-900/95">
                      <div className="flex items-center justify-between gap-2 border-b border-zinc-100 px-3 py-2 text-[11px] dark:border-zinc-800">
                        <span className="flex min-w-0 items-center gap-1.5">
                          <span className="font-bold text-blue-500">›</span>
                          <span className="truncate font-medium text-zinc-900 dark:text-zinc-100">
                            {tr('hero.steps.pick_query')}
                          </span>
                          <span className="inline-block h-3.5 w-0.5 shrink-0 animate-pulse bg-blue-500" aria-hidden="true" />
                        </span>
                        <span className="shrink-0 rounded-md bg-zinc-100 px-1.5 py-0.5 text-[9.5px] font-bold text-zinc-700 dark:bg-zinc-800 dark:text-zinc-300">
                          Safari · 1 lines
                        </span>
                      </div>
                      <div className="space-y-0.5 p-1.5 text-[11px]">
                        <div className="flex items-center justify-between rounded-lg bg-[#e0eeff] px-2 py-1.5 dark:bg-blue-500/20">
                          <span className="flex min-w-0 items-center gap-1.5">
                            <span className="rounded bg-zinc-200/90 px-1.5 py-0.5 font-mono text-[9.5px] font-bold text-zinc-800 dark:bg-zinc-700 dark:text-zinc-100">
                              ›
                            </span>
                            <span className="truncate font-medium text-zinc-900 dark:text-zinc-100">
                              {tr('hero.steps.pick_run_custom')}
                            </span>
                          </span>
                          <span className="ml-1.5 font-mono text-[10px] font-bold text-blue-600 dark:text-blue-400">↵</span>
                        </div>
                        <div className="flex items-center justify-between rounded-lg px-2 py-1 text-zinc-500 dark:text-zinc-400">
                          <span className="flex min-w-0 items-center gap-1.5">
                            <span className="rounded bg-zinc-100 px-1.5 py-0.5 font-mono text-[9.5px] font-bold text-zinc-700 dark:bg-zinc-800 dark:text-zinc-300">
                              default
                            </span>
                            <span className="truncate">Default prompt</span>
                          </span>
                        </div>
                        <div className="flex items-center justify-between rounded-lg px-2 py-1 text-zinc-500 dark:text-zinc-400">
                          <span className="flex min-w-0 items-center gap-1.5">
                            <span className="rounded bg-blue-100 px-1.5 py-0.5 font-mono text-[9.5px] font-bold text-blue-600 dark:bg-blue-500/20 dark:text-blue-300">
                              /email
                            </span>
                            <span className="truncate">Polish into email…</span>
                          </span>
                          <span className="font-mono text-[9.5px] opacity-65">/mail</span>
                        </div>
                        <div className="flex items-center justify-between rounded-lg px-2 py-1 text-zinc-500 dark:text-zinc-400">
                          <span className="flex min-w-0 items-center gap-1.5">
                            <span className="rounded bg-blue-100 px-1.5 py-0.5 font-mono text-[9.5px] font-bold text-blue-600 dark:bg-blue-500/20 dark:text-blue-300">
                              /replay
                            </span>
                            <span className="truncate">Draft concise reply…</span>
                          </span>
                          <span className="font-mono text-[9.5px] opacity-65">/r</span>
                        </div>
                      </div>
                      <div className="border-t border-zinc-100 bg-zinc-50/90 px-3 py-1.5 font-mono text-[9.5px] text-zinc-400 dark:border-zinc-800 dark:bg-zinc-950/60">
                        ↑↓ choose · ↵ run · esc close
                      </div>
                    </div>
                  )}

                  {/* Step 3: Compact Result Popover anchored at selection caret with Replace / Copy / Discard */}
                  {step === 3 && (
                    <div className="absolute left-4 top-[84px] z-20 w-[min(344px,calc(100%-2rem))] overflow-hidden rounded-2xl border border-zinc-200/90 bg-white/95 shadow-2xl backdrop-blur-md sm:left-14 dark:border-zinc-700/90 dark:bg-zinc-900/95">
                      <div className="bg-blue-500/[0.06] px-3.5 py-3 dark:bg-blue-400/[0.08]">
                        <div className="text-[10px] font-bold uppercase tracking-wider text-blue-600 dark:text-blue-400">
                          {tr('hero.steps.pick_result_title')}
                        </div>
                        <p className="mt-1 text-xs leading-relaxed text-zinc-800 dark:text-zinc-200">
                          {tr('hero.steps.pick_result_body')}
                        </p>
                      </div>
                      <div className="flex items-center gap-4 border-t border-zinc-200/80 px-3.5 py-2 text-[11px] dark:border-zinc-800">
                        <span className="inline-flex items-center gap-1 font-semibold text-zinc-900 dark:text-zinc-100">
                          <kbd className="rounded bg-zinc-100 px-1 py-0.5 font-mono text-[10px] dark:bg-zinc-800">↵</kbd>
                          {tr('hero.steps.pick_action_replace')}
                        </span>
                        <span className="inline-flex items-center gap-1 text-zinc-500 dark:text-zinc-400">
                          <kbd className="rounded bg-zinc-100 px-1 py-0.5 font-mono text-[10px] dark:bg-zinc-800">⌘C</kbd>
                          {tr('hero.steps.pick_action_copy')}
                        </span>
                        <span className="inline-flex items-center gap-1 text-zinc-500 dark:text-zinc-400">
                          <kbd className="rounded bg-zinc-100 px-1 py-0.5 font-mono text-[10px] dark:bg-zinc-800">Esc</kbd>
                          {tr('hero.steps.pick_action_discard')}
                        </span>
                      </div>
                    </div>
                  )}
                </div>
              )}
        </div>

        {/* Bottom Caption + Step Dots */}
        <div className="flex items-center justify-between gap-3 border-t border-zinc-200/80 bg-white/85 px-4 py-2.5 text-xs text-zinc-600 backdrop-blur-sm dark:border-zinc-800 dark:bg-zinc-950/85 dark:text-zinc-400">
          <span className="truncate">{footerHint}</span>
          <div className="flex shrink-0 items-center gap-1.5">
            {Array.from({ length: totalSteps }).map((_, idx) => (
              <button
                key={idx}
                type="button"
                aria-label={`Step ${idx + 1}`}
                onClick={() => {
                  setStep(idx)
                  setPaused(true)
                }}
                className={`h-1.5 cursor-pointer rounded-full transition-all ${
                  idx === step
                    ? 'w-5 bg-zinc-900 dark:bg-zinc-50'
                    : 'w-1.5 bg-zinc-300 hover:bg-zinc-400 dark:bg-zinc-700'
                }`}
              />
            ))}
          </div>
        </div>
      </div>
    </div>
  )
}
