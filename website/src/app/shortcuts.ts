import { useCallback, useEffect, useRef, useState } from 'react'

export function isEditableTarget(target: EventTarget | null): boolean {
  if (!(target instanceof HTMLElement))
    return false
  const tag = target.tagName
  if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT')
    return true
  return target.isContentEditable || Boolean(target.closest('[contenteditable="true"]'))
}

export function useKeydown(handler: (event: KeyboardEvent) => void, enabled = true) {
  const ref = useRef(handler)
  ref.current = handler

  useEffect(() => {
    if (!enabled)
      return
    function listener(event: KeyboardEvent) {
      ref.current(event)
    }
    window.addEventListener('keydown', listener)
    return () => window.removeEventListener('keydown', listener)
  }, [enabled])
}

/** Syncs dark mode with `localStorage.getItem('theme')` (shared with marketing ThemeToggle). */
export function useAppTheme() {
  const [dark, setDark] = useState<boolean>(() => {
    if (typeof document === 'undefined')
      return false
    return document.documentElement.classList.contains('dark')
  })

  const toggleDark = useCallback(() => {
    setDark((prev) => {
      const next = !prev
      document.documentElement.classList.toggle('dark', next)
      try {
        localStorage.setItem('theme', next ? 'dark' : 'light')
      }
      catch {
        // Ignore storage errors
      }
      return next
    })
  }, [])

  return { dark, toggleDark }
}
