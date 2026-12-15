import type { Locale } from '@/lib/i18n'
import type { PlatformKey } from '@/lib/releases'
import { Button } from '@base-ui/react/button'
import { useEffect, useState } from 'react'
import { $t } from '@/lib/i18n'
import { detectClientPlatform } from '@/lib/releases'

export type InstallTarget = 'desktop' | 'cli' | 'powershell'

const DESKTOP_UNIX_CMD = 'curl -fsSL https://typo.yuler.cc/install-desktop.sh | sh'
const CLI_INSTALL_CMD = 'curl -fsSL https://typo.yuler.cc/install.sh | sh'
const DESKTOP_WIN_CMD = 'irm https://typo.yuler.cc/install.ps1 | iex'

export function CliInstallBlock({
  locale,
  compact = false,
  defaultTarget,
  platform,
}: {
  locale: Locale
  compact?: boolean
  defaultTarget?: InstallTarget
  platform?: PlatformKey | null
}) {
  const tr = $t(locale)
  const [target, setTarget] = useState<InstallTarget>(defaultTarget ?? 'desktop')
  const [copied, setCopied] = useState(false)

  useEffect(() => {
    if (defaultTarget)
      return
    const detected = platform ?? detectClientPlatform()
    if (detected === 'windows')
      setTarget('powershell')
  }, [defaultTarget, platform])

  const command = target === 'cli'
    ? CLI_INSTALL_CMD
    : target === 'powershell'
      ? DESKTOP_WIN_CMD
      : DESKTOP_UNIX_CMD

  const scriptPath = target === 'cli'
    ? '/install.sh'
    : target === 'powershell'
      ? '/install.ps1'
      : '/install-desktop.sh'

  const promptPrefix = target === 'powershell' ? 'PS> ' : '$ '

  const hint = target === 'cli'
    ? tr('cli.install.hint')
    : target === 'powershell'
      ? tr('install.powershell.hint')
      : tr('install.desktop.hint')

  const tabs: Array<{ id: InstallTarget, label: string }> = [
    { id: 'desktop', label: tr('install.tab.desktop') },
    { id: 'cli', label: tr('install.tab.cli') },
    { id: 'powershell', label: tr('install.tab.powershell') },
  ]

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
    <div className={compact ? 'mx-auto w-full max-w-2xl text-left' : 'w-full text-left'}>
      <div className="mb-2.5 flex flex-wrap items-center justify-between gap-2 text-xs text-zinc-500 dark:text-zinc-400">
        <div className="inline-flex flex-nowrap items-center gap-0.5 overflow-x-auto rounded-lg border border-zinc-200 bg-zinc-100 p-0.5 no-scrollbar dark:border-zinc-800 dark:bg-zinc-950">
          {tabs.map(tab => (
            <button
              key={tab.id}
              type="button"
              onClick={() => setTarget(tab.id)}
              className={`shrink-0 cursor-pointer whitespace-nowrap rounded-md px-2.5 py-1 text-xs font-medium transition ${
                target === tab.id
                  ? 'bg-white text-zinc-900 shadow-xs dark:bg-zinc-800 dark:text-zinc-50'
                  : 'text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>

        <a
          href={scriptPath}
          target="_blank"
          rel="noreferrer"
          className="shrink-0 whitespace-nowrap underline decoration-zinc-300 underline-offset-4 transition hover:text-zinc-900 dark:decoration-zinc-700 dark:hover:text-zinc-100"
        >
          {tr('install.view_script', { script: scriptPath.slice(1) })}
        </a>
      </div>

      <div className="flex items-center justify-between gap-3 rounded-xl border border-zinc-300 bg-zinc-950 px-3.5 py-3 text-zinc-100 shadow-xs sm:px-4 dark:border-zinc-700">
        <code className="overflow-x-auto whitespace-nowrap font-mono text-xs sm:text-sm no-scrollbar">
          <span className="select-none text-zinc-500">{promptPrefix}</span>
          {command}
        </code>

        <Button
          type="button"
          onClick={handleCopy}
          className={`shrink-0 cursor-pointer rounded-md px-3 py-1.5 text-xs font-semibold transition focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-zinc-400 ${
            copied
              ? 'border border-green-500/40 bg-green-500/15 text-green-400'
              : 'bg-zinc-800 text-zinc-100 hover:bg-zinc-700'
          }`}
        >
          {copied ? tr('cli.install.copied') : tr('cli.install.copy')}
        </Button>
      </div>

      {!compact && (
        <p className="mt-2.5 text-xs text-zinc-500 dark:text-zinc-400">
          {hint}
        </p>
      )}
    </div>
  )
}
