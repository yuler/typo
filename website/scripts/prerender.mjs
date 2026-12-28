import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const webRoot = path.resolve(__dirname, '..')
const distDir = path.join(webRoot, 'dist')
const ssrEntry = path.join(webRoot, 'dist-ssr', 'entry-server.js')

const template = fs.readFileSync(path.join(distDir, 'index.html'), 'utf8')
const { getRoutes, render } = await import(pathToFileURL(ssrEntry).href)

function escapeAttr(str) {
  return String(str)
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
}

const routes = getRoutes()

for (const route of routes) {
  const { html, title, description, lang } = render(route)
  const rendered = template
    .replace('<html lang="en">', `<html lang="${escapeAttr(lang)}">`)
    .replace('<!--app-title-->', escapeAttr(title))
    .replace('<!--app-description-->', escapeAttr(description))
    .replace('<!--app-html-->', html)

  const targetDir = route === '/' ? distDir : path.join(distDir, route.replace(/^\/+/, ''))
  fs.mkdirSync(targetDir, { recursive: true })
  fs.writeFileSync(path.join(targetDir, 'index.html'), rendered, 'utf8')
}

console.log(`Prerendered ${routes.length} routes into ${distDir}`)
