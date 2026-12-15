import type * as React from 'react'
import { useCurrentFrame } from 'remotion'
import { mono, sans } from '../theme'

export type StatusPillState = 'capturing' | 'refining' | 'done'

interface StatusPillProps {
  state: StatusPillState
  label: string
  elapsedSeconds?: number
}

export const StatusPill: React.FC<StatusPillProps> = ({ state, label, elapsedSeconds = 0.8 }) => {
  const frame = useCurrentFrame()
  const isDone = state === 'done'

  return (
    <div
      style={{
        display: 'inline-flex',
        alignItems: 'center',
        gap: 18,
        padding: '18px 34px',
        borderRadius: 999,
        background: 'rgba(255, 255, 255, 0.96)',
        border: '1px solid rgba(228, 228, 231, 0.95)',
        boxShadow: '0 22px 60px rgba(15, 23, 42, 0.16), 0 4px 14px rgba(15, 23, 42, 0.06)',
        fontFamily: sans,
      }}
    >
      {isDone
        ? (
            <svg width={32} height={32} viewBox="0 0 24 24" fill="none" stroke="#16a34a" strokeWidth={2.8} strokeLinecap="round" strokeLinejoin="round">
              <circle cx="12" cy="12" r="9.5" stroke="#bbf7d0" fill="#dcfce7" />
              <path d="M8.5 12.5l2.3 2.3 4.8-5.2" />
            </svg>
          )
        : (
            <svg
              width={32}
              height={32}
              viewBox="0 0 24 24"
              fill="none"
              stroke="#2563eb"
              strokeWidth={2.6}
              strokeLinecap="round"
              style={{ transform: `rotate(${frame * 10}deg)` }}
            >
              <circle cx="12" cy="12" r="9" stroke="rgba(37, 99, 235, 0.16)" />
              <path d="M21 12a9 9 0 0 1-9 9" />
            </svg>
          )}
      <span style={{ fontSize: 30, fontWeight: 700, color: '#18181b', letterSpacing: '-0.02em' }}>
        {label}
      </span>
      {!isDone && (
        <span style={{ fontFamily: mono, fontSize: 26, fontWeight: 500, color: '#a1a1aa', fontVariantNumeric: 'tabular-nums' }}>
          {elapsedSeconds.toFixed(1)}
          s
        </span>
      )}
    </div>
  )
}
