import type { Identity } from '@/lib/api'
import { useEffect, useState } from 'react'
import { homePath } from '@/app/paths'
import { ApiError, quietApi } from '@/lib/api'

const STORAGE_KEY = 'typo:auth-summary'

export interface AuthSummary {
  href: string
  name: string
  avatarUrl: string | null
}

export function identityToAuthSummary(identity: Identity): AuthSummary {
  const account = identity.accounts.find(a => a.active) ?? identity.accounts[0]
  return {
    href: homePath(identity),
    name: account?.user.name ?? identity.name,
    avatarUrl: account?.user.avatar_url || null,
  }
}

export function readAuthSummary(): AuthSummary | null {
  if (typeof window === 'undefined')
    return null
  try {
    const raw = window.sessionStorage.getItem(STORAGE_KEY)
    if (!raw)
      return null
    const parsed = JSON.parse(raw) as Partial<AuthSummary>
    if (typeof parsed.href === 'string' && typeof parsed.name === 'string') {
      return {
        href: parsed.href,
        name: parsed.name,
        avatarUrl: typeof parsed.avatarUrl === 'string' ? parsed.avatarUrl : null,
      }
    }
  }
  catch {
    // Ignore storage or JSON errors
  }
  return null
}

export function writeAuthSummary(identity: Identity): AuthSummary {
  const summary = identityToAuthSummary(identity)
  if (typeof window !== 'undefined') {
    try {
      window.sessionStorage.setItem(STORAGE_KEY, JSON.stringify(summary))
    }
    catch {
      // Ignore storage errors
    }
  }
  return summary
}

export function clearAuthSummary(): void {
  if (typeof window === 'undefined')
    return
  try {
    window.sessionStorage.removeItem(STORAGE_KEY)
  }
  catch {
    // Ignore storage errors
  }
}

/**
 * Probes `/api/v1/identity` on the client for prerendered marketing pages.
 * Starts as `null` so SSR and initial hydration match, then uses sessionStorage
 * cache immediately while revalidating in the background.
 */
export function useMarketingAuth(): AuthSummary | null {
  const [summary, setSummary] = useState<AuthSummary | null>(null)

  useEffect(() => {
    const cached = readAuthSummary()
    if (cached)
      setSummary(cached)

    let cancelled = false
    quietApi.identity()
      .then((identity) => {
        if (cancelled)
          return
        setSummary(writeAuthSummary(identity))
      })
      .catch((error) => {
        if (cancelled)
          return
        if (error instanceof ApiError && error.status === 401) {
          clearAuthSummary()
          setSummary(null)
        }
      })

    return () => {
      cancelled = true
    }
  }, [])

  return summary
}
