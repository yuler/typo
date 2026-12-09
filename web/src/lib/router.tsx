import type { AnchorHTMLAttributes, MouseEvent, ReactNode } from 'react'
import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react'

interface RouterContextValue {
  pathname: string
  navigate: (to: string) => void
}

const RouterContext = createContext<RouterContextValue>({
  pathname: '/',
  navigate: () => {},
})

function normalizePathname(raw: string): string {
  const [pathOnly] = raw.split(/[?#]/)
  if (!pathOnly || pathOnly === '/')
    return '/'
  return pathOnly.replace(/\/+$/, '') || '/'
}

export function RouterProvider({
  initialPath,
  children,
}: {
  initialPath?: string
  children: ReactNode
}) {
  const [pathname, setPathname] = useState<string>(() => {
    if (initialPath !== undefined)
      return normalizePathname(initialPath)
    if (typeof window !== 'undefined')
      return normalizePathname(window.location.pathname)
    return '/'
  })

  useEffect(() => {
    if (typeof window === 'undefined')
      return
    const handlePopState = () => {
      setPathname(normalizePathname(window.location.pathname))
    }
    window.addEventListener('popstate', handlePopState)
    return () => window.removeEventListener('popstate', handlePopState)
  }, [])

  const navigate = useCallback((to: string) => {
    if (typeof window === 'undefined')
      return

    const [pathAndQuery, hash] = to.split('#')
    const nextPathname = normalizePathname(pathAndQuery || window.location.pathname)
    const nextUrl = hash ? `${nextPathname}#${hash}` : nextPathname

    if (nextPathname !== pathname || hash) {
      window.history.pushState({}, '', nextUrl)
      setPathname(nextPathname)
    }

    if (hash) {
      window.requestAnimationFrame(() => {
        document.getElementById(hash)?.scrollIntoView({ behavior: 'smooth' })
      })
    }
    else {
      window.scrollTo({ top: 0 })
    }
  }, [pathname])

  const value = useMemo(() => ({ pathname, navigate }), [pathname, navigate])

  return <RouterContext.Provider value={value}>{children}</RouterContext.Provider>
}

export function useRouter() {
  return useContext(RouterContext)
}

export function Link({
  href = '/',
  onClick,
  target,
  ...rest
}: AnchorHTMLAttributes<HTMLAnchorElement>) {
  const { navigate } = useRouter()

  function handleClick(event: MouseEvent<HTMLAnchorElement>) {
    onClick?.(event)
    if (
      event.defaultPrevented
      || event.button !== 0
      || event.metaKey
      || event.ctrlKey
      || event.shiftKey
      || event.altKey
      || target === '_blank'
    ) {
      return
    }
    if (
      href.startsWith('http://')
      || href.startsWith('https://')
      || href.startsWith('//')
      || href.startsWith('mailto:')
      || href.startsWith('tel:')
      || href === '/install.sh'
    ) {
      return
    }
    event.preventDefault()
    navigate(href)
  }

  return <a href={href} target={target} onClick={handleClick} {...rest} />
}
