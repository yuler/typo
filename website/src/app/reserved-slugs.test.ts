// Website top-level paths share the URL space with account slugs (`/:slug`), so each one
// must be reserved in core (or be too short to ever be a slug).

import { describe, expect, it } from 'bun:test'
import fs from 'node:fs'
import path from 'node:path'
import { MARKETING_LOCALE_PREFIXES, MARKETING_SECTIONS } from '@/lib/marketing-routes'
import { APP_PATHS } from './paths'

const initializer = fs.readFileSync(
  path.resolve(import.meta.dir, '../../../core/config/initializers/account_slug.rb'),
  'utf8',
)

const reserved = new Set(initializer.match(/RESERVED_SLUGS\s*=\s*%w\[([^\]]*)\]/)?.[1]?.split(/\s+/).filter(Boolean))
const minLength = Number(initializer.match(/LENGTH\s*=\s*(\d+)\.\./)?.[1])

function topLevel(route: string): string {
  return route.split('/').filter(Boolean)[0] ?? ''
}

describe('core RESERVED_SLUGS', () => {
  it('parses the reserved slug list and length from core', () => {
    expect(reserved.size).toBeGreaterThan(0)
    expect(minLength).toBeGreaterThan(0)
  })

  it.each([...MARKETING_SECTIONS])('reserves the marketing section /%s', (section) => {
    expect(reserved.has(section)).toBe(true)
  })

  it.each([...MARKETING_LOCALE_PREFIXES])('locale prefix /%s cannot be a slug', (prefix) => {
    expect(reserved.has(prefix) || prefix.length < minLength).toBe(true)
  })

  it.each(Object.values(APP_PATHS))('reserves the account app path %s', (route) => {
    expect(reserved.has(topLevel(route))).toBe(true)
  })
})
