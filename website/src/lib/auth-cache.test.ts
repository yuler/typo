import type { Identity } from '@/lib/api'
import { describe, expect, it } from 'bun:test'
import { identityToAuthSummary } from './auth-cache'

function makeIdentity(accounts: Identity['accounts']): Identity {
  return {
    id: 'id-1',
    email: 'ada@example.com',
    staff: false,
    name: 'Ada',
    accounts,
  }
}

describe('identityToAuthSummary', () => {
  it('points to the active account slug with avatar and user name', () => {
    const identity = makeIdentity([
      {
        id: 'acc-1',
        name: 'Personal',
        slug: 'ada',
        personal: true,
        active: false,
        user: { id: 'u-1', name: 'Ada Personal', role: 'owner', avatar_url: 'https://example.com/a.png' },
      },
      {
        id: 'acc-2',
        name: 'Acme',
        slug: 'acme',
        personal: false,
        active: true,
        user: { id: 'u-2', name: 'Ada Acme', role: 'admin', avatar_url: 'https://example.com/b.png' },
      },
    ])

    expect(identityToAuthSummary(identity)).toEqual({
      href: '/acme',
      name: 'Ada Acme',
      avatarUrl: 'https://example.com/b.png',
    })
  })

  it('falls back to /onboarding when the user has no accounts yet', () => {
    const identity = makeIdentity([])
    expect(identityToAuthSummary(identity)).toEqual({
      href: '/onboarding',
      name: 'Ada',
      avatarUrl: null,
    })
  })
})
