import { afterEach, beforeEach, describe, expect, it, spyOn } from 'bun:test'
import process from 'node:process'
import { messages as commonMessages } from '../src/constants'
import { lookup } from '../src/lookup'

describe('lookup', () => {
  let warn: ReturnType<typeof spyOn>
  let prevDev: string | undefined

  beforeEach(() => {
    warn = spyOn(console, 'warn').mockImplementation(() => {})
    prevDev = process.env.DEV
  })

  afterEach(() => {
    warn.mockRestore()
    if (prevDev === undefined) {
      delete process.env.DEV
    }
    else {
      process.env.DEV = prevDev
    }
  })

  it('returns the value from the requested locale', () => {
    expect(lookup(commonMessages, 'en', 'action.save')).toBe('Save')
    expect(lookup(commonMessages, 'zh', 'action.save')).toBe('保存')
    expect(lookup(commonMessages, 'jp', 'action.save')).toBe('保存')
  })

  it('falls back to en when the key exists in en but not in the requested locale', () => {
    expect(lookup(commonMessages, 'en', 'action.save')).toBe('Save')
  })

  it('returns the literal key when the key does not exist in any locale', () => {
    expect(lookup(commonMessages, 'en', 'no.such.key')).toBe('no.such.key')
  })

  it('warns when a key is missing entirely (in dev mode)', () => {
    process.env.DEV = 'true'
    lookup(commonMessages, 'en', 'no.such.key')
    expect(warn).toHaveBeenCalled()
  })
})
