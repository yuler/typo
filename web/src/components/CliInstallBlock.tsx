import type { Locale } from '@/lib/i18n'
import type { PlatformKey } from '@/lib/releases'
import { Button } from '@base-ui/react/button'
import { useEffect, useState } from 'react'
import { $t } from '@/lib/i18n'
import { detectClientPlatform } from '@/lib/releases'

type InstallTarget = 'desktop' | 'cli'

const CLI_INSTALL_CMD = 'curl -fsSL https://typo.yuler.cc/install.sh | sh'
const DESKTOP_UNIX_CMD = 'curl -fsSL https://typo.yuler.cc/install-desktop.sh | sh'
const DESKTOP_WIN_CMD = 'irm https://typo.yuler.cc/install.ps1 | iex'

export function CliInstallBlock({
  locale,
  compact = false,
  defaultTarget = 'desktop',
  platform,
}: {
  locale: Locale
  compact?: boolean
  defaultTarget?: InstallTarget
  platform?: PlatformKey | null
}) {
  const tr = $t(locale)
  const [target, setTarget] = useState<InstallTarget>(defaultTarget)
  const [detectedPlatform, setDetectedPlatform] = useState<PlatformKey>('macos')
  const [copied, setCopied] = useState(false)

  useEffect(() => {
    setDetectedPlatform(detectClientPlatform())
  }, [])

  const activePlatform = platform ?? detectedPlatform
  const isWindowsDesktop = target === 'desktop' && activePlatform === 'windows'
  const command = target === 'cli'
    ? CLI_INSTALL_CMD
    : isWindowsDesktop
      ? DESKTOP_WIN_CMD
      : DESKTOP_UNIX_CMD
  const scriptPath = target === 'cli'
    ? '/install.sh'
    : isWindowsDesktop
      ? '/install.ps1'
      : '/install-desktop.sh'
  const promptPrefix = isWindowsDesktop ? 'PS> ' : '$ '

  async function handleCopy() {
    try {
      await navigator.clipboard.writeText(command)
      setCopied(true)
      window.setTimeout(setCopied, 2000, false)
    }
    catch {
      // Ignore clipboard errors
    }
  }

  return (
    <div className={compact ? 'mx-auto w-full max-w-xl text-left' : 'w-full text-left'}>
      <div className="mb-2 flex items-center justify-between gap-2 text-xs text-zinc-500 dark:text-zinc-400">
        <div className="inline-flex items-center gap-1 rounded-lg bg-zinc-100 p-0.5 dark:bg-zinc-800/80">
          <button
            type="button"
            onClick={() => setTarget('desktop')}
            className={`cursor-pointer rounded-md px-2.5 py-1 text-xs font-medium transition ${
              target === 'desktop'
                ? 'bg-white text-zinc-900 shadow-xs dark:bg-zinc-900 dark:text-zinc-100'
                : 'text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
            }`}
          >
            {tr('install.tab.desktop')}
          </button>
          <button
            type="button"
            onClick={() => setTarget('cli')}
            className={`cursor-pointer rounded-md px-2.5 py-1 text-xs font-medium transition ${
              target === 'cli'
                ? 'bg-white text-zinc-900 shadow-xs dark:bg-zinc-900 dark:text-zinc-100'
                : 'text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
            }`}
          >
            {tr('install.tab.cli')}
          </button>
        </div>

        <a
          href={scriptPath}
          target="_blank"
          rel="noreferrer"
          className="underline decoration-zinc-300 underline-offset-4 transition hover:text-zinc-900 dark:decoration-zinc-600 dark:hover:text-zinc-100"
        >
          {tr('install.view_script', { script: scriptPath.slice(1) })}
        </a>
      </div>

      <div className="flex items-center justify-between gap-3 rounded-xl border border-zinc-200 bg-zinc-950 px-4 py-3 text-zinc-100 shadow-sm dark:border-zinc-700/80 dark:bg-zinc-950/90">
        <code className="overflow-x-auto whitespace-nowrap font-mono text-xs sm:text-sm no-scrollbar">
          <span className="select-none text-zinc-500">{promptPrefix}</span>
          {command}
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
          {target === 'desktop' ? tr('install.desktop.hint') : tr('cli.install.hint')}
        </p>
      )}
    </div>
  )
}
