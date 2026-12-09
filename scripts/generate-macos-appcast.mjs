#!/usr/bin/env bun
import fs from 'node:fs'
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

function escapeXml(value) {
  return String(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll('\'', '&apos;')
}

const {
  version,
  build,
  dmg,
  signature,
  'sig-file': sigFile,
  repo = 'yuler/typo',
  'min-os': minOs = '14.0',
  out,
} = parseArgs(process.argv)

if (!version || !build || !dmg || !out || (!signature && !sigFile)) {
  console.error(
    'Usage: bun scripts/generate-macos-appcast.mjs --version <X.Y.Z> --build <N> --dmg <path> (--signature <edSig> | --sig-file <path>) --out <appcast.xml> [--repo <owner/repo>] [--min-os <14.0>]',
  )
  process.exit(1)
}

const cleanVersion = version.replace(/^v/, '')
const tag = `v${cleanVersion}`
const edSignature = (signature || fs.readFileSync(sigFile, 'utf8')).trim()
if (!edSignature) {
  console.error('error: Sparkle EdDSA signature is empty')
  process.exit(1)
}

const stats = fs.statSync(dmg)
const fileName = dmg.split('/').pop()
const downloadUrl = `https://github.com/${repo}/releases/download/${tag}/${encodeURIComponent(fileName)}`
const releaseNotesUrl = `https://github.com/${repo}/releases/tag/${tag}`
const pubDate = new Date().toUTCString()

const xml = `<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <title>Typo</title>
    <link>https://github.com/${escapeXml(repo)}/releases</link>
    <description>Typo macOS release feed</description>
    <language>en</language>
    <item>
      <title>Version ${escapeXml(cleanVersion)}</title>
      <pubDate>${escapeXml(pubDate)}</pubDate>
      <sparkle:version>${escapeXml(build)}</sparkle:version>
      <sparkle:shortVersionString>${escapeXml(cleanVersion)}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>${escapeXml(minOs)}</sparkle:minimumSystemVersion>
      <sparkle:releaseNotesLink>${escapeXml(releaseNotesUrl)}</sparkle:releaseNotesLink>
      <enclosure url="${escapeXml(downloadUrl)}" length="${stats.size}" type="application/octet-stream" sparkle:edSignature="${escapeXml(edSignature)}" />
    </item>
  </channel>
</rss>
`

fs.writeFileSync(out, xml, 'utf8')
console.log(`Wrote Sparkle appcast for v${cleanVersion} (build ${build}) -> ${out}`)
