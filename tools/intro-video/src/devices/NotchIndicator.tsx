import type * as React from 'react'
import { useCurrentFrame } from 'remotion'
import { mono, sans } from '../theme'

export type NotchState = 'idle' | 'working' | 'done'

interface NotchIndicatorProps {
  state: NotchState
  label: string
  elapsedSeconds?: number
}

export const NotchIndicator: React.FC<NotchIndicatorProps> = ({ state, label, elapsedSeconds = 0.8 }) => {
  const frame = useCurrentFrame()
  const isWorking = state === 'working'
  const isDone = state === 'done'

  const width = isWorking ? 440 : isDone ? 360 : 230
  const padding = isWorking ? '16px 28px 20px' : '12px 24px 14px'
  const barPos = ((Math.sin(frame / 18) + 1) / 2) * 60

  return (
    <div
      style={{
        position: 'absolute',
        top: 0,
        left: '50%',
        transform: 'translateX(-50%)',
        zIndex: 30,
        display: 'flex',
        justifyContent: 'center',
      }}
    >
      <div
        style={{
          width,
          padding,
          borderBottomLeftRadius: 28,
          borderBottomRightRadius: 28,
          background: '#000000',
          color: '#ffffff',
          boxShadow: state === 'idle' ? 'none' : '0 20px 50px rgba(0, 0, 0, 0.38)',
          fontFamily: sans,
        }}
      >
        {state === 'idle' && (
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 8, fontSize: 18, color: '#a1a1aa', fontWeight: 600 }}>
            <span style={{ width: 8, height: 8, borderRadius: 99, background: '#4ade80' }} />
            <span>
              typo ·
              {label}
            </span>
          </div>
        )}

        {isWorking && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 14 }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                <svg
                  width={24}
                  height={24}
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="#60a5fa"
                  strokeWidth={2.8}
                  strokeLinecap="round"
                  style={{ transform: `rotate(${frame * 10}deg)` }}
                >
                  <circle cx="12" cy="12" r="9" stroke="rgba(96, 165, 250, 0.25)" />
                  <path d="M21 12a9 9 0 0 1-9 9" />
                </svg>
                <span style={{ fontSize: 22, fontWeight: 700, letterSpacing: '-0.01em' }}>{label}</span>
              </div>
              <span style={{ fontFamily: mono, fontSize: 20, color: 'rgba(255,255,255,0.6)', fontVariantNumeric: 'tabular-nums' }}>
                {elapsedSeconds.toFixed(1)}
                s
              </span>
            </div>
            <div style={{ height: 5, width: '100%', borderRadius: 99, background: 'rgba(255,255,255,0.16)', overflow: 'hidden', position: 'relative' }}>
              <div
                style={{
                  position: 'absolute',
                  top: 0,
                  bottom: 0,
                  width: '40%',
                  left: `${barPos}%`,
                  borderRadius: 99,
                  background: '#60a5fa',
                }}
              />
            </div>
          </div>
        )}

        {isDone && (
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 10, fontSize: 22, fontWeight: 700 }}>
            <svg width={24} height={24} viewBox="0 0 24 24" fill="none" stroke="#4ade80" strokeWidth={3} strokeLinecap="round" strokeLinejoin="round">
              <path d="M20 6 9 17l-5-5" />
            </svg>
            <span>{label}</span>
          </div>
        )}
      </div>
    </div>
  )
}
