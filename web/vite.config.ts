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

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const repoRoot = path.resolve(__dirname, '..')
const installShPath = path.resolve(__dirname, 'public/install.sh')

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

/** Serve /install.sh as text/plain so browsers render it instead of downloading. */
function installShPlainText(): Plugin {
  function attach(server: ViteDevServer | PreviewServer) {
    server.middlewares.use((req, res, next) => {
      if (req.url?.split('?')[0] !== '/install.sh') {
        next()
        return
      }
      try {
        const body = fs.readFileSync(installShPath)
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
    name: 'install-sh-plain-text',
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
    installShPlainText(),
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
