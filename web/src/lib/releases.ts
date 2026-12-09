import type { ReleaseData } from '@typo/releases'

function compareSemverDesc(a: string, b: string): number {
  const pa = a.split('.').map(part => Number.parseInt(part, 10) || 0)
  const pb = b.split('.').map(part => Number.parseInt(part, 10) || 0)
  const len = Math.max(pa.length, pb.length)

  for (let i = 0; i < len; i += 1) {
    const diff = (pb[i] ?? 0) - (pa[i] ?? 0)
    if (diff !== 0)
      return diff
  }
  return 0
}

const modules = import.meta.glob<{ default: ReleaseData }>('../../../packages/releases/data/*.json', { eager: true })

export const releases: ReleaseData[] = Object.values(modules)
  .map(m => m.default)
  .sort((a, b) => compareSemverDesc(a.version, b.version))

export function getAssetUrl(version: string, assetName: string) {
  return `https://github.com/yuler/typo/releases/download/v${version}/${assetName}`
}
