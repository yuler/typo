import type { Plugin, PreviewServer, ViteDevServer } from 'vite'
import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import process from 'node:process'
import { fileURLToPath } from 'node:url'
import mdx from '@mdx-js/rollup'
import tailwindcss from '@tailwindcss/vite'
import react from '@vitejs/plugin-react'
import remarkFrontmatter from 'remark-frontmatter'
import remarkGfm from 'remark-gfm'
import remarkMdxFrontmatter from 'remark-mdx-frontmatter'
import { defineConfig } from 'vite'
import { isPlainTextScriptPath } from './src/lib/plain-text-scripts'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const repoRoot = path.resolve(__dirname, '..')
const publicDir = path.resolve(__dirname, 'public')

function resolveAppVersion(): string {
  const fromEnv = process.env.TYPO_VERSION?.trim().replace(/^v/, '')
  if (fromEnv)
    return fromEnv

  try {
    const out = execFileSync(
      'git',
      ['-C', repoRoot, 'tag', '--list', 'v[0-9]*.[0-9]*.[0-9]*', '--sort=-v:refname'],
      { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] },
    )
    const match = out
      .split('\n')
      .map(line => line.trim())
      .find(line => /^v\d+\.\d+\.\d+$/.test(line))
    if (match)
      return match.slice(1)
  }
  catch {
    // Fallback below
  }

  return '0.0.0'
}

function resolvePublicScript(urlPath: string): string | null {
  const pathname = decodeURIComponent(urlPath.split(/[?#]/)[0] || '')
  if (!pathname.startsWith('/') || !isPlainTextScriptPath(pathname))
    return null

  const filePath = path.resolve(publicDir, pathname.slice(1))
  const rel = path.relative(publicDir, filePath)
  if (!rel || rel.startsWith('..') || path.isAbsolute(rel))
    return null
  if (!fs.existsSync(filePath) || !fs.statSync(filePath).isFile())
    return null
  return filePath
}

/** Serve public shell scripts as text/plain so browsers render them instead of downloading. */
function publicScriptsPlainText(): Plugin {
  function attach(server: ViteDevServer | PreviewServer) {
    server.middlewares.use((req, res, next) => {
      const filePath = req.url ? resolvePublicScript(req.url) : null
      if (!filePath) {
        next()
        return
      }
      try {
        const body = fs.readFileSync(filePath)
        res.statusCode = 200
        res.setHeader('Content-Type', 'text/plain; charset=utf-8')
        res.setHeader('Content-Length', String(body.byteLength))
        res.end(body)
      }
      catch (error) {
        next(error)
      }
    })
  }

  return {
    name: 'public-scripts-plain-text',
    configureServer: attach,
    configurePreviewServer: attach,
  }
}

export default defineConfig({
  plugins: [
    {
      enforce: 'pre',
      ...mdx({
        include: /\.(md|mdx)$/,
        providerImportSource: '@mdx-js/react',
        remarkPlugins: [
          remarkGfm,
          remarkFrontmatter,
          [remarkMdxFrontmatter, { name: 'frontmatter' }],
        ],
      }),
    },
    react(),
    tailwindcss(),
    publicScriptsPlainText(),
  ],
  resolve: {
    alias: {
      '@': path.resolve(__dirname, 'src'),
    },
  },
  define: {
    __APP_VERSION__: JSON.stringify(resolveAppVersion()),
  },
})
