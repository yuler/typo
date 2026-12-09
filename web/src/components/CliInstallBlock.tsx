import type { Locale } from '@/lib/i18n'
import { Button } from '@base-ui/react/button'
import { useState } from 'react'
import { $t } from '@/lib/i18n'

export const CLI_INSTALL_CMD = 'curl -fsSL https://typo.yuler.cc/install.sh | sh'

export function CliInstallBlock({
  locale,
  compact = false,
}: {
  locale: Locale
  compact?: boolean
}) {
  const tr = $t(locale)
  const [copied, setCopied] = useState(false)

  async function handleCopy() {
    try {
      await navigator.clipboard.writeText(CLI_INSTALL_CMD)
      setCopied(true)
      window.setTimeout(() => setCopied(false), 2000)
    }
    catch {
      // Ignore clipboard errors
    }
  }

  return (
    <div className={compact ? 'mx-auto w-full max-w-xl text-left' : 'w-full text-left'}>
      <div className="mb-2 flex items-center justify-between text-xs text-zinc-500 dark:text-zinc-400">
        <span className="font-medium text-zinc-700 dark:text-zinc-300">{tr('cli.install.label')}</span>
        <a
          href="/install.sh"
          target="_blank"
          rel="noreferrer"
          className="underline decoration-zinc-300 underline-offset-4 transition hover:text-zinc-900 dark:decoration-zinc-600 dark:hover:text-zinc-100"
        >
          {tr('cli.install.view_script')}
        </a>
      </div>

      <div className="flex items-center justify-between gap-3 rounded-xl border border-zinc-200 bg-zinc-950 px-4 py-3 text-zinc-100 shadow-sm dark:border-zinc-700/80 dark:bg-zinc-950/90">
        <code className="overflow-x-auto whitespace-nowrap font-mono text-xs sm:text-sm no-scrollbar">
          <span className="select-none text-zinc-500">$ </span>
          {CLI_INSTALL_CMD}
        </code>

        <Button
          type="button"
          onClick={handleCopy}
          className="shrink-0 cursor-pointer rounded-md bg-zinc-800 px-3 py-1.5 text-xs font-medium text-zinc-100 transition hover:bg-zinc-700 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-zinc-400"
        >
          {copied ? tr('cli.install.copied') : tr('cli.install.copy')}
        </Button>
      </div>

      {!compact && (
        <p className="mt-2 text-xs text-zinc-500 dark:text-zinc-400">
          {tr('cli.install.hint')}
        </p>
      )}
    </div>
  )
}
