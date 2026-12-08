import { Button } from '@base-ui/react/button'
import { useState } from 'react'

const INSTALL_CMD = 'curl -fsSL https://typo.yuler.cc/install.sh | sh'

export function App() {
  const [copied, setCopied] = useState(false)

  async function handleCopy() {
    await navigator.clipboard.writeText(INSTALL_CMD)
    setCopied(true)
    window.setTimeout(() => setCopied(false), 2000)
  }

  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-8 bg-neutral-50 px-6 text-neutral-900">
      <div className="flex flex-col items-center gap-4 text-center">
        <img src="/logo.png" alt="Typo" className="h-14 w-14" />
        <div className="space-y-2">
          <h1 className="text-3xl font-semibold tracking-tight">Typo</h1>
          <p className="max-w-md text-sm text-neutral-600">
            AI-powered text refinement across desktop, CLI, and web.
          </p>
        </div>
      </div>

      <section className="w-full max-w-xl space-y-2.5">
        <div className="flex items-center justify-between text-xs text-neutral-500">
          <span className="font-medium text-neutral-700">Install CLI</span>
          <a
            href="/install.sh"
            target="_blank"
            rel="noreferrer"
            className="underline decoration-neutral-300 underline-offset-4 transition hover:text-neutral-900"
          >
            View install.sh
          </a>
        </div>

        <div className="flex items-center justify-between gap-3 rounded-xl border border-neutral-200 bg-neutral-950 px-4 py-3 text-neutral-100 shadow-xs">
          <code className="overflow-x-auto font-mono text-xs sm:text-sm whitespace-nowrap">
            <span className="select-none text-neutral-500">$ </span>
            {INSTALL_CMD}
          </code>

          <Button
            type="button"
            onClick={handleCopy}
            className="shrink-0 rounded-md bg-neutral-800 px-3 py-1.5 text-xs font-medium text-neutral-100 transition hover:bg-neutral-700 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-neutral-400"
          >
            {copied ? 'Copied' : 'Copy'}
          </Button>
        </div>
      </section>
    </main>
  )
}
