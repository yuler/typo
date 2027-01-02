import { describe, expect, it } from 'bun:test'
import { avatarInitial } from './utils'

describe('avatarInitial', () => {
  it('returns the uppercased first character of a Latin name', () => {
    expect(avatarInitial('yuler')).toBe('Y')
    expect(avatarInitial('  ada lovelace ')).toBe('A')
  })

  it('preserves CJK and Unicode surrogate-pair characters', () => {
    expect(avatarInitial('陈明')).toBe('陈')
    expect(avatarInitial('🦊 Fox')).toBe('🦊')
  })

  it('falls back to ? for empty or missing names', () => {
    expect(avatarInitial('')).toBe('?')
    expect(avatarInitial('   ')).toBe('?')
    expect(avatarInitial(null)).toBe('?')
    expect(avatarInitial(undefined)).toBe('?')
  })
})
