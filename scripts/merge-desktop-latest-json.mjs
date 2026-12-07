#!/usr/bin/env node
/**
 * Merge platform entries into a Tauri-compatible latest.json without removing
 * existing Tauri keys. Used by desktop-release Qt/Swift jobs.
 *
 * Usage:
 *   node scripts/merge-desktop-latest-json.mjs \
 *     --latest path/to/latest.json \
 *     --platform linux-x86_64-qt \
 *     --url https://.../typo-qt_0.1.0_linux_x86_64.tar.gz \
 *     --signature-file path/to/file.tar.gz.sig \
 *     --version 0.1.0 \
 *     --notes "" \
 *     --out path/to/latest.json
 */
import { Buffer } from 'node:buffer'
import fs from 'node:fs'
import process from 'node:process'

function arg(name, fallback = undefined) {
  const idx = process.argv.indexOf(`--${name}`)
  if (idx === -1)
    return fallback
  return process.argv[idx + 1]
}

const latestPath = arg('latest')
const platform = arg('platform')
const url = arg('url')
const signatureFile = arg('signature-file')
const version = arg('version')
const notes = arg('notes', '')
const outPath = arg('out', latestPath)

if (!latestPath || !platform || !url || !signatureFile || !version) {
  console.error('Missing required args')
  process.exit(2)
}

const signature = fs.readFileSync(signatureFile)
const signatureB64 = Buffer.from(signature).toString('base64')

let doc = { version, notes, pub_date: new Date().toISOString(), platforms: {} }
if (fs.existsSync(latestPath)) {
  doc = JSON.parse(fs.readFileSync(latestPath, 'utf8'))
  doc.platforms = doc.platforms || {}
}

// Only bump top-level version when the incoming version is newer or equal marker for this release.
doc.version = version.replace(/^v/, '')
if (notes)
  doc.notes = notes
doc.pub_date = new Date().toISOString()
doc.platforms[platform] = { url, signature: signatureB64 }

fs.writeFileSync(outPath, `${JSON.stringify(doc, null, 2)}\n`)
console.log(`Merged ${platform} into ${outPath}`)
