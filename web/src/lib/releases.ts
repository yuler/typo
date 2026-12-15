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

export function getLatestVersion(): string {
  if (typeof __APP_VERSION__ === 'string' && __APP_VERSION__ && __APP_VERSION__ !== '0.0.0')
    return __APP_VERSION__
  return releases[0]?.version || '0.0.0'
}

export type PlatformKey = 'macos' | 'windows' | 'linux'

export interface LatestDownloadAsset {
  name: string
  platform: PlatformKey
  label: string
  url: string
}

export function getAssetUrl(version: string, assetName: string) {
  return `https://github.com/yuler/typo/releases/download/v${version}/${assetName}`
}

export function getLatestAssetUrl(assetName: string) {
  return `https://github.com/yuler/typo/releases/latest/download/${assetName}`
}

export const LATEST_DESKTOP_ASSETS: Record<PlatformKey, LatestDownloadAsset[]> = {
  macos: [
    {
      platform: 'macos',
      label: 'macOS (Universal)',
      name: 'typo-macos.dmg',
      url: getLatestAssetUrl('typo-macos.dmg'),
    },
  ],
  windows: [
    {
      platform: 'windows',
      label: 'x64 Installer (.exe)',
      name: 'typo-windows-x64-setup.exe',
      url: getLatestAssetUrl('typo-windows-x64-setup.exe'),
    },
  ],
  linux: [
    {
      platform: 'linux',
      label: 'Debian / Ubuntu (.deb)',
      name: 'typo-gui-amd64.deb',
      url: getLatestAssetUrl('typo-gui-amd64.deb'),
    },
    {
      platform: 'linux',
      label: 'Fedora / openSUSE (.rpm)',
      name: 'typo-gui-x86_64.rpm',
      url: getLatestAssetUrl('typo-gui-x86_64.rpm'),
    },
  ],
}

export function detectClientPlatform(): PlatformKey {
  if (typeof window === 'undefined')
    return 'macos'
  const ua = window.navigator.userAgent.toLowerCase()
  if (ua.includes('win'))
    return 'windows'
  if (ua.includes('linux'))
    return 'linux'
  return 'macos'
}
