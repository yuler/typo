import { execFileSync } from 'node:child_process'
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
