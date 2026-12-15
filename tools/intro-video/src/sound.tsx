import type * as React from 'react'
import { Audio, interpolate, Sequence, staticFile } from 'remotion'
import { clamp } from './components'
import { useIntro } from './context'

export type SfxName = 'click' | 'whoosh' | 'pop' | 'typing'

const LEVEL: Record<SfxName, number> = { click: 0.75, whoosh: 0.35, pop: 0.6, typing: 0.45 }
const DEFAULT_FRAMES: Record<SfxName, number> = { click: 18, pop: 24, whoosh: 48, typing: 120 }

export const Sfx: React.FC<{ name: SfxName, at: number, frames?: number, volume?: number }> = ({ name, at, frames, volume = 1 }) => {
  const { assets, muted } = useIntro()
  if (muted)
    return null
  const src = assets?.sfx?.[name] ?? staticFile(`audio/${name}.wav`)
  const duration = Math.max(1, Math.round(frames ?? DEFAULT_FRAMES[name]))
  return (
    <Sequence from={Math.round(at)} durationInFrames={duration} layout="none">
      <Audio src={src} volume={LEVEL[name] * volume} />
    </Sequence>
  )
}

export const Music: React.FC<{ frames: number, duck: [number, number] }> = ({ frames, duck: [from, to] }) => {
  const { assets, muted } = useIntro()
  if (muted)
    return null
  const src = assets?.music ?? staticFile('audio/music.wav')
  return (
    <Audio
      src={src}
      volume={f =>
        interpolate(f, [0, 30, frames - 90, frames], [0, 1, 1, 0], clamp)
        * interpolate(f, [from - 15, from, to, to + 20], [1, 0.3, 0.3, 1], clamp)}
    />
  )
}

export const Voice: React.FC<{ at: number }> = ({ at }) => {
  const { assets, locale, muted } = useIntro()
  if (muted)
    return null
  const src = assets?.voice ?? (locale === 'zh' ? staticFile('voice.wav') : undefined)
  if (!src)
    return null
  return (
    <Sequence from={Math.round(at)} durationInFrames={240} layout="none">
      <Audio src={src} />
    </Sequence>
  )
}
