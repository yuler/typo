import { StrictMode } from 'react'
import { renderToString } from 'react-dom/server'
import { App, resolvePageMeta } from '@/App'
import { getAllPrerenderRoutes } from '@/lib/content'

export function getRoutes(): string[] {
  return getAllPrerenderRoutes()
}

export function render(url: string): { html: string, title: string, description: string, lang: string } {
  const meta = resolvePageMeta(url)
  const html = renderToString(
    <StrictMode>
      <App initialPath={url} />
    </StrictMode>,
  )
  return { html, ...meta }
}
