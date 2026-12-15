export const sans = '\'Inter\', \'PingFang SC\', \'Hiragino Sans\', \'Noto Sans CJK SC\', \'Noto Sans JP\', ui-sans-serif, system-ui, -apple-system, sans-serif'
export const mono = '\'JetBrains Mono\', ui-monospace, SFMono-Regular, Menlo, monospace'

export const FPS = 60
export const WIDTH = 1920
export const HEIGHT = 1080

export const color = {
  text: '#11161c',
  brand: '#ff1018',
  secondary: '#52525b',
  muted: '#a1a1aa',
  bg: '#ffffff',
  bg2: '#fafafa',
  border: '#e4e4e7',
  accent: '#3b82f6',
  selection: 'rgba(59,130,246,0.22)',
  green: '#22c55e',
  red: '#ef4444',
  capsule: '#262626',
  capsuleRing: '#343434',
  capsuleBorder: 'rgba(255,255,255,0.1)',
  capsuleBlue: '#60a5fa',
  capsuleBlueText: 'rgba(219,234,254,0.9)',
  capsuleGreen: '#4ade80',
}

export const sec = (s: number) => Math.round(s * FPS)
