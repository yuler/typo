/// <reference types="vite/client" />

declare const __APP_VERSION__: string

declare module '*.mdx' {
  import type { ComponentType } from 'react'

  export const frontmatter: Record<string, any>
  const MDXContent: ComponentType<{ components?: Record<string, ComponentType<any>> }>
  export default MDXContent
}

declare module '*.md' {
  import type { ComponentType } from 'react'

  export const frontmatter: Record<string, any>
  const MDContent: ComponentType<{ components?: Record<string, ComponentType<any>> }>
  export default MDContent
}
