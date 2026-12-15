import type * as React from 'react'
import { AbsoluteFill, spring, useCurrentFrame, useVideoConfig } from 'remotion'
import { Words } from '../components'
import { useIntro } from '../context'
import { Sfx } from '../sound'
import { color, mono, sans, sec } from '../theme'

export const OUTRO_FRAMES = sec(3)

const Pill: React.FC<{ children: string }> = ({ children }) => (
  <div
    style={{
      fontFamily: mono,
      fontSize: 28,
      color: color.text,
      padding: '14px 26px',
      borderRadius: 14,
      background: color.bg,
      border: `1px solid ${color.border}`,
      boxShadow: '0 10px 30px rgba(15,23,42,0.06)',
    }}
  >
    {children}
  </div>
)

export function Outro() {
  const frame = useCurrentFrame()
  const { fps } = useVideoConfig()
  const { copy } = useIntro()
  const pop = spring({ frame, fps, config: { damping: 12, stiffness: 150 } })
  const line = spring({ frame: frame - 20, fps, config: { damping: 18 } })
  const links = spring({ frame: frame - 32, fps, config: { damping: 18 } })

  return (
    <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center', gap: 40 }}>
      <Sfx name="pop" at={2} />
      <div style={{ display: 'flex', alignItems: 'center', gap: 36 }}>
        <div
          style={{
            width: 132,
            height: 132,
            borderRadius: 34,
            background: '#18181b',
            color: '#fafafa',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            fontFamily: sans,
            fontSize: 72,
            fontWeight: 800,
            boxShadow: '0 20px 50px rgba(15,23,42,0.18)',
            transform: `scale(${pop}) rotate(${(1 - pop) * -16}deg)`,
          }}
        >
          T
        </div>
        <Words text={copy.name} size={140} weight={800} delay={6} />
      </div>
      <div style={{ fontFamily: sans, fontSize: 42, color: color.secondary, letterSpacing: '-0.02em', opacity: line, transform: `translateY(${(1 - line) * 20}px)` }}>
        {copy.tagline}
      </div>
      <div style={{ display: 'flex', gap: 20, opacity: links, transform: `translateY(${(1 - links) * 20}px)` }}>
        <Pill>{copy.url}</Pill>
        <Pill>{copy.repo}</Pill>
      </div>
    </AbsoluteFill>
  )
}
