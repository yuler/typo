import type { ReactElement, ReactNode } from 'react'
import { Tabs as BaseTabs } from '@base-ui/react/tabs'
import { Children, isValidElement } from 'react'

export function Tab({ children }: { label: string, children?: ReactNode }) {
  return <>{children}</>
}

export function Tabs({ children }: { children?: ReactNode }) {
  const tabElements = Children.toArray(children).filter(
    (child): child is ReactElement<{ label: string, children?: ReactNode }> =>
      isValidElement(child) && typeof (child.props as { label?: unknown }).label === 'string',
  )

  if (tabElements.length === 0)
    return <div>{children}</div>

  const defaultValue = tabElements[0].props.label

  return (
    <BaseTabs.Root defaultValue={defaultValue} className="not-prose my-6">
      <BaseTabs.List className="flex gap-1 border-b border-zinc-200 dark:border-zinc-800">
        {tabElements.map(tab => (
          <BaseTabs.Tab
            key={tab.props.label}
            value={tab.props.label}
            className="cursor-pointer border-b-2 border-transparent px-4 py-2 text-sm font-medium text-zinc-600 transition-colors hover:text-zinc-900 data-[selected]:border-zinc-900 data-[selected]:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100 dark:data-[selected]:border-zinc-100 dark:data-[selected]:text-zinc-50"
          >
            {tab.props.label}
          </BaseTabs.Tab>
        ))}
      </BaseTabs.List>
      {tabElements.map(tab => (
        <BaseTabs.Panel
          key={tab.props.label}
          value={tab.props.label}
          className="mdx-prose prose prose-zinc dark:prose-invert max-w-none pt-4"
        >
          {tab.props.children}
        </BaseTabs.Panel>
      ))}
    </BaseTabs.Root>
  )
}

export function DocImage({
  src,
  alt = '',
  caption,
}: {
  src: string | { src: string }
  alt?: string
  caption?: string
}) {
  const resolvedSrc = typeof src === 'string' ? src : src?.src
  return (
    <figure className="not-prose my-6">
      <img
        src={resolvedSrc}
        alt={alt}
        loading="lazy"
        decoding="async"
        className="w-full rounded-xl border border-zinc-200 shadow-sm dark:border-zinc-800"
      />
      {caption && (
        <figcaption className="mt-2 text-center text-xs text-zinc-500 dark:text-zinc-400">
          {caption}
        </figcaption>
      )}
    </figure>
  )
}

export const mdxComponents = {
  Tabs,
  Tab,
  DocImage,
}
