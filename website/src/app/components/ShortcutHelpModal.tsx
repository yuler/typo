import { KeyboardIcon, XIcon } from 'lucide-react'
import { useT } from '../i18n'
import { useKeydown } from '../shortcuts'

export function ShortcutHelpModal({
  open,
  staff,
  onClose,
}: {
  open: boolean
  staff: boolean
  onClose: () => void
}) {
  const t = useT()

  useKeydown((event) => {
    if (event.key === 'Escape') {
      event.preventDefault()
      onClose()
    }
  }, open)

  if (!open)
    return null

  const navShortcuts = [
    { key: '1', label: t('app.nav.overview') },
    { key: '2', label: t('app.nav.sessions') },
    ...(staff ? [{ key: '3', label: t('app.nav.admin') }] : []),
  ]

  const uiShortcuts = [
    { key: '[', label: t('app.shortcuts.toggle_sidebar') },
    { key: 't', label: t('app.shortcuts.toggle_theme') },
    { key: '?', label: t('app.shortcuts.show_help') },
  ]

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4"
      onClick={onClose}
      role="dialog"
      aria-modal="true"
      aria-label={t('app.shortcuts.title')}
    >
      <div
        className="w-full max-w-md overflow-hidden rounded-lg border border-border-strong bg-background shadow-2xl"
        onClick={event => event.stopPropagation()}
      >
        <div className="flex items-center justify-between border-b border-border px-4 py-3">
          <div className="flex items-center gap-2">
            <KeyboardIcon className="size-4 text-muted-foreground" />
            <h2 className="text-sm font-semibold">{t('app.shortcuts.title')}</h2>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="inline-flex size-6 cursor-pointer items-center justify-center rounded text-muted-foreground transition-colors hover:bg-hover hover:text-foreground"
            aria-label={t('app.shortcuts.close')}
          >
            <XIcon className="size-4" />
          </button>
        </div>

        <div className="space-y-4 px-4 py-4 text-xs">
          <div>
            <div className="mb-1.5 text-[11px] font-medium text-muted-foreground">{t('app.shortcuts.navigation')}</div>
            <div className="divide-y divide-border rounded-md border border-border bg-panel">
              {navShortcuts.map(item => (
                <div key={item.key} className="flex items-center justify-between px-3 py-2">
                  <span>{item.label}</span>
                  <kbd className="font-mono-tabular rounded border border-border-strong bg-background px-1.5 py-0.5 text-[11px]">
                    {item.key}
                  </kbd>
                </div>
              ))}
            </div>
          </div>

          <div>
            <div className="mb-1.5 text-[11px] font-medium text-muted-foreground">{t('app.shortcuts.interface')}</div>
            <div className="divide-y divide-border rounded-md border border-border bg-panel">
              {uiShortcuts.map(item => (
                <div key={item.key} className="flex items-center justify-between px-3 py-2">
                  <span>{item.label}</span>
                  <kbd className="font-mono-tabular rounded border border-border-strong bg-background px-1.5 py-0.5 text-[11px]">
                    {item.key}
                  </kbd>
                </div>
              ))}
            </div>
          </div>
        </div>

        <div className="flex items-center justify-between border-t border-border bg-panel px-4 py-2.5 text-[11px] text-muted-foreground">
          <span>{t('app.shortcuts.hint_inputs')}</span>
          <span>{t('app.shortcuts.hint_close')}</span>
        </div>
      </div>
    </div>
  )
}
