#!/usr/bin/env node
import { Buffer } from 'node:buffer'
import fs from 'node:fs'
import path from 'node:path'
import process from 'node:process'

function parseArgs(argv) {
  const args = {}
  for (let i = 2; i < argv.length; i += 1) {
    const key = argv[i]
    if (key.startsWith('--')) {
      args[key.slice(2)] = argv[i + 1]
      i += 1
    }
  }
  return args
}

const { version, dir, repo = 'yuler/typo', out } = parseArgs(process.argv)

if (!version || !dir || !out) {
  console.error('Usage: node scripts/generate-tauri-latest-json.mjs --version <X.Y.Z> --dir <assets_dir> --out <latest.json> [--repo <owner/repo>]')
  process.exit(1)
}

const cleanVersion = version.replace(/^v/, '')
const tag = `v${cleanVersion}`
const files = fs.readdirSync(dir)

const platforms = {}

function registerPlatform(key, fileName, { base64Sig = false } = {}) {
  const sigName = `${fileName}.sig`
  if (!files.includes(fileName) || !files.includes(sigName))
    return
  const sigPath = path.join(dir, sigName)
  const signature = base64Sig
    ? Buffer.from(fs.readFileSync(sigPath)).toString('base64')
    : fs.readFileSync(sigPath, 'utf8').trim()
  if (!signature)
    return
  platforms[key] = {
    signature,
    url: `https://github.com/${repo}/releases/download/${tag}/${encodeURIComponent(fileName)}`,
  }
}

for (const file of files) {
  if (file.endsWith('.sig'))
    continue

  if (file.startsWith('typo-qt_') && file.endsWith('.tar.gz')) {
    // Qt sideload: signature field is base64 of the minisign .sig file bytes.
    if (file.includes('aarch64') || file.includes('arm64'))
      registerPlatform('linux-aarch64-qt', file, { base64Sig: true })
    else
      registerPlatform('linux-x86_64-qt', file, { base64Sig: true })
  }
  else if (file.endsWith('.app.tar.gz')) {
    if (file.includes('aarch64') || file.includes('arm64')) {
      registerPlatform('darwin-aarch64', file)
    }
    else if (file.includes('x64') || file.includes('x86_64')) {
      registerPlatform('darwin-x86_64', file)
    }
    else {
      registerPlatform('darwin-aarch64', file)
      registerPlatform('darwin-x86_64', file)
    }
  }
  else if (file.endsWith('.AppImage')) {
    if (file.includes('aarch64') || file.includes('arm64')) {
      registerPlatform('linux-aarch64', file)
    }
    else {
      registerPlatform('linux-x86_64', file)
    }
  }
  else if (file.endsWith('-setup.exe') || file.endsWith('.nsis.zip')) {
    if (!platforms['windows-x86_64']) {
      registerPlatform('windows-x86_64', file)
    }
  }
  else if (file.endsWith('.msi')) {
    if (!platforms['windows-x86_64']) {
      registerPlatform('windows-x86_64', file)
    }
  }
}

const payload = {
  version: cleanVersion,
  notes: `See https://github.com/${repo}/releases/tag/${tag}`,
  pub_date: new Date().toISOString(),
  platforms,
}

fs.writeFileSync(out, `${JSON.stringify(payload, null, 2)}\n`, 'utf8')
console.log(`Generated ${out} with platforms: ${Object.keys(platforms).join(', ') || '(none)'}`)
