import type { Locale } from '@/lib/i18n'
import { useEffect, useState } from 'react'
import { $t } from '@/lib/i18n'

const STEP_DURATION_MS = 3400

export function HeroStepsDemo({ locale }: { locale: Locale }) {
  const tr = $t(locale)
  const [step, setStep] = useState(0)
  const [paused, setPaused] = useState(false)

  const steps = [
    { num: '01', label: tr('hero.steps.s1') },
    { num: '02', label: tr('hero.steps.s2') },
    { num: '03', label: tr('hero.steps.s3') },
  ]

  useEffect(() => {
    if (typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      setPaused(true)
      return
    }
    if (paused)
      return

    const id = window.setInterval(() => {
      setStep(prev => (prev + 1) % 3)
    }, STEP_DURATION_MS)
    return () => window.clearInterval(id)
  }, [paused])

  return (
    <div
      className="w-full"
      onMouseEnter={() => setPaused(true)}
      onMouseLeave={() => setPaused(false)}
    >
      {/* Clickable 3-step switcher */}
      <div className="mb-3 flex items-center justify-between gap-2">
        <div className="grid flex-1 grid-cols-3 gap-1.5 rounded-xl border border-zinc-200 bg-white/80 p-1 backdrop-blur-sm dark:border-zinc-800 dark:bg-zinc-900/80" role="tablist">
          {steps.map((item, idx) => {
            const active = idx === step
            return (
              <button
                key={item.num}
                type="button"
                role="tab"
                aria-selected={active}
                onClick={() => {
                  setStep(idx)
                  setPaused(true)
                }}
                className={`flex cursor-pointer items-center justify-center gap-1.5 rounded-lg px-2 py-1.5 text-xs font-semibold transition ${
                  active
                    ? 'bg-zinc-900 text-zinc-50 shadow-xs dark:bg-zinc-50 dark:text-zinc-950'
                    : 'text-zinc-500 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
                }`}
              >
                <span className="font-mono text-[10px] opacity-70">{item.num}</span>
                <span className="truncate">{item.label}</span>
              </button>
            )
          })}
        </div>
      </div>

      {/* macOS Desktop Stage */}
      <div className="relative overflow-hidden rounded-2xl border border-zinc-200/90 bg-white shadow-xl dark:border-zinc-800 dark:bg-zinc-900">
        {/* Mini macOS Menu Bar */}
        <div className="flex items-center justify-between border-b border-zinc-200/80 bg-zinc-100/90 px-3.5 py-2 text-[11px] text-zinc-500 dark:border-zinc-800 dark:bg-zinc-950/90 dark:text-zinc-400">
          <div className="flex items-center gap-2">
            <span className="inline-flex items-center gap-1.5" aria-hidden="true">
              <span className="h-2.5 w-2.5 rounded-full bg-zinc-300 dark:bg-zinc-700" />
              <span className="h-2.5 w-2.5 rounded-full bg-zinc-300 dark:bg-zinc-700" />
              <span className="h-2.5 w-2.5 rounded-full bg-zinc-300 dark:bg-zinc-700" />
            </span>
            <span className="ml-1 font-medium text-zinc-700 dark:text-zinc-300">WeChat</span>
          </div>
          <div className="flex items-center gap-2">
            <span
              className={`inline-flex h-5 w-5 items-center justify-center rounded border text-[10px] font-extrabold transition ${
                step === 1
                  ? 'border-blue-500 bg-blue-500 text-white'
                  : 'border-zinc-300 bg-white text-zinc-800 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-200'
              }`}
            >
              T
            </span>
            <span className="font-mono text-[10px]">⇧⌘X</span>
          </div>
        </div>

        {/* Interactive Workspace */}
        <div className="relative min-h-[285px] bg-zinc-50/70 p-4 sm:min-h-[305px] sm:p-5 dark:bg-zinc-950/60">
          {/* Floating macOS Capturing Pill (Step 2) */}
          <div
            className={`pointer-events-none flex justify-center transition-all duration-300 ${
              step === 1
                ? 'mb-3 translate-y-0 opacity-100'
                : 'mb-0 h-0 -translate-y-2 overflow-hidden opacity-0'
            }`}
          >
            <div className="inline-flex items-center gap-2 rounded-full border border-zinc-200 bg-white px-3.5 py-1.5 text-xs font-semibold text-zinc-900 shadow-md dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100">
              <svg
                className="h-3.5 w-3.5 animate-spin text-blue-500"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                strokeWidth="2.8"
                strokeLinecap="round"
                aria-hidden="true"
              >
                <circle cx="12" cy="12" r="9" className="opacity-20" />
                <path d="M21 12a9 9 0 0 1-9 9" />
              </svg>
              <span>Capturing</span>
              <span className="font-mono text-[11px] font-normal text-zinc-400">1.2s</span>
            </div>
          </div>

          {/* Composer Card */}
          <div className="rounded-xl border border-zinc-200 bg-white p-4 shadow-xs dark:border-zinc-800 dark:bg-zinc-900">
            <div className="flex items-center justify-between text-[11px] text-zinc-400">
              <span>{tr('hero.steps.composer_label')}</span>
              <span className="font-mono">
                {step === 0 ? 'WeChat · 1 lines' : step === 1 ? '⇧⌘X / ⇧⌘/' : tr('hero.steps.done_badge')}
              </span>
            </div>

            <div className="mt-3 min-h-[56px] text-sm leading-relaxed">
              {step < 2
                ? (
                    <span className="rounded bg-blue-500/15 px-1 py-0.5 text-zinc-900 ring-1 ring-blue-500/30 dark:bg-blue-400/20 dark:text-zinc-50 dark:ring-blue-400/30">
                      {tr('hero.steps.draft')}
                    </span>
                  )
                : (
                    <span className="rounded bg-green-500/15 px-1 py-0.5 font-medium text-zinc-900 ring-1 ring-green-500/30 dark:bg-green-400/15 dark:text-zinc-50 dark:ring-green-400/30">
                      {tr('hero.steps.polished')}
                    </span>
                  )}
            </div>
          </div>

          {/* Step-specific bottom visual */}
          {step === 0 && (
            <div className="mt-4 flex items-center justify-between rounded-xl border border-dashed border-zinc-300 bg-white/70 px-3.5 py-2.5 text-xs text-zinc-600 dark:border-zinc-700 dark:bg-zinc-900/60 dark:text-zinc-400">
              <span>{tr('hero.steps.s1_hint')}</span>
              <div className="inline-flex items-center gap-1 font-mono">
                {['⇧', '⌘', 'X'].map(k => (
                  <kbd
                    key={k}
                    className="rounded border border-zinc-300 bg-white px-1.5 py-0.5 text-[11px] font-bold text-zinc-900 shadow-2xs dark:border-zinc-700 dark:bg-zinc-800 dark:text-zinc-100"
                  >
                    {k}
                  </kbd>
                ))}
              </div>
            </div>
          )}

          {step === 1 && (
            <div className="mt-3 overflow-hidden rounded-xl border border-zinc-200 bg-white shadow-lg dark:border-zinc-700 dark:bg-zinc-900">
              <div className="flex items-center justify-between border-b border-zinc-100 px-3 py-2 text-xs dark:border-zinc-800">
                <span className="flex items-center gap-1.5 text-zinc-400">
                  <span className="font-bold text-blue-500">›</span>
                  <span>Type a prompt or /key...</span>
                </span>
                <span className="rounded bg-zinc-100 px-1.5 py-0.5 text-[10px] font-semibold text-zinc-600 dark:bg-zinc-800 dark:text-zinc-300">
                  WeChat · 1 lines
                </span>
              </div>
              <div className="space-y-0.5 p-1.5 text-xs">
                <div className="flex items-center justify-between rounded-lg bg-blue-50 px-2.5 py-1.5 dark:bg-blue-500/15">
                  <div className="flex items-center gap-2">
                    <span className="rounded bg-zinc-200/80 px-1.5 py-0.5 font-mono text-[10px] font-bold text-zinc-800 dark:bg-zinc-700 dark:text-zinc-100">
                      default
                    </span>
                    <span className="font-medium text-zinc-900 dark:text-zinc-100">Default prompt</span>
                  </div>
                  <span className="font-mono text-[11px] font-bold text-blue-600 dark:text-blue-400">↵</span>
                </div>
                <div className="flex items-center justify-between rounded-lg px-2.5 py-1 text-zinc-500 dark:text-zinc-400">
                  <div className="flex items-center gap-2">
                    <span className="rounded bg-blue-100 px-1.5 py-0.5 font-mono text-[10px] font-bold text-blue-600 dark:bg-blue-500/20 dark:text-blue-300">
                      /email
                    </span>
                    <span className="truncate">{tr('hero.steps.cmd_email')}</span>
                  </div>
                  <span className="font-mono text-[10px] opacity-70">/mail</span>
                </div>
                <div className="flex items-center justify-between rounded-lg px-2.5 py-1 text-zinc-500 dark:text-zinc-400">
                  <div className="flex items-center gap-2">
                    <span className="rounded bg-blue-100 px-1.5 py-0.5 font-mono text-[10px] font-bold text-blue-600 dark:bg-blue-500/20 dark:text-blue-300">
                      /replay
                    </span>
                    <span className="truncate">{tr('hero.steps.cmd_reply')}</span>
                  </div>
                  <span className="font-mono text-[10px] opacity-70">/r</span>
                </div>
              </div>
            </div>
          )}

          {step === 2 && (
            <div className="mt-4 flex items-center justify-between rounded-xl border border-green-500/30 bg-green-500/10 px-3.5 py-2.5 text-xs text-green-700 dark:text-green-300">
              <span className="inline-flex items-center gap-1.5 font-semibold">
                <svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" strokeWidth="2.6" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                  <path d="M20 6 9 17l-5-5" />
                </svg>
                {tr('hero.steps.s3_hint')}
              </span>
              <span className="font-mono text-[11px] opacity-80">1.2s</span>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}
