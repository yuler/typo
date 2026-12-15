import type * as React from 'react'
import { useCurrentFrame } from 'remotion'
import { mono, sans } from '../theme'

export interface QuickPickRow {
  badge: string
  description: string
  alias?: string
  isDefault?: boolean
}

interface QuickPickProps {
  query: string
  placeholder: string
  sourceBadge: string
  rows: QuickPickRow[]
  selectedIndex: number
  footerHint: string
  result?: {
    title: string
    body: string
    replaceLabel: string
    copyLabel: string
    discardLabel: string
  }
}

export const QuickPick: React.FC<QuickPickProps> = ({
  query,
  placeholder,
  sourceBadge,
  rows,
  selectedIndex,
  footerHint,
  result,
}) => {
  const frame = useCurrentFrame()
  const caretOn = Math.floor(frame / 22) % 2 === 0

  return (
    <div
      style={{
        width: 720,
        borderRadius: 26,
        background: 'rgba(255, 255, 255, 0.97)',
        border: '1px solid #e4e4e7',
        boxShadow: '0 40px 100px rgba(15, 23, 42, 0.22), 0 8px 24px rgba(15, 23, 42, 0.08)',
        overflow: 'hidden',
        fontFamily: sans,
      }}
    >
      {/* Top input row */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 18,
          padding: '22px 28px',
          borderBottom: '1px solid #f4f4f5',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 14, minWidth: 0, flex: 1 }}>
          <span style={{ color: '#2563eb', fontWeight: 800, fontSize: 28, lineHeight: 1 }}>›</span>
          <div style={{ display: 'flex', alignItems: 'center', fontSize: 27, color: query ? '#18181b' : '#a1a1aa', fontWeight: query ? 500 : 400 }}>
            <span>{query || placeholder}</span>
            {!result && (
              <span
                style={{
                  display: 'inline-block',
                  width: 3,
                  height: 30,
                  marginLeft: 2,
                  borderRadius: 2,
                  background: '#2563eb',
                  opacity: caretOn ? 1 : 0,
                }}
              />
            )}
          </div>
        </div>
        <div
          style={{
            flexShrink: 0,
            padding: '8px 16px',
            borderRadius: 10,
            background: '#f4f4f5',
            color: '#18181b',
            fontSize: 20,
            fontWeight: 700,
          }}
        >
          {sourceBadge}
        </div>
      </div>

      {result
        ? (
            <div>
              <div style={{ padding: '26px 30px', background: 'rgba(37, 99, 235, 0.06)' }}>
                <div style={{ fontSize: 18, fontWeight: 700, letterSpacing: '0.08em', textTransform: 'uppercase', color: '#2563eb', marginBottom: 10 }}>
                  {result.title}
                </div>
                <div style={{ fontSize: 27, lineHeight: 1.55, color: '#18181b', fontWeight: 500 }}>
                  {result.body}
                </div>
              </div>
              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: 32,
                  padding: '18px 28px',
                  borderTop: '1px solid #e4e4e7',
                  background: '#ffffff',
                  fontSize: 21,
                }}
              >
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 10, fontWeight: 700, color: '#18181b' }}>
                  <span style={{ fontFamily: mono, padding: '3px 10px', borderRadius: 8, background: '#f4f4f5', fontSize: 19 }}>↵</span>
                  {result.replaceLabel}
                </span>
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 10, fontWeight: 600, color: '#52525b' }}>
                  <span style={{ fontFamily: mono, padding: '3px 10px', borderRadius: 8, background: '#f4f4f5', fontSize: 19 }}>⌘C</span>
                  {result.copyLabel}
                </span>
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 10, fontWeight: 500, color: '#71717a' }}>
                  <span style={{ fontFamily: mono, padding: '3px 10px', borderRadius: 8, background: '#f4f4f5', fontSize: 19 }}>Esc</span>
                  {result.discardLabel}
                </span>
              </div>
            </div>
          )
        : (
            <>
              <div style={{ padding: '14px 16px', display: 'flex', flexDirection: 'column', gap: 6 }}>
                {rows.map((row, idx) => {
                  const active = idx === selectedIndex
                  return (
                    <div
                      key={row.badge}
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'space-between',
                        gap: 18,
                        padding: '15px 18px',
                        borderRadius: 16,
                        background: active ? '#e0eeff' : 'transparent',
                      }}
                    >
                      <div style={{ display: 'flex', alignItems: 'center', gap: 16, minWidth: 0, flex: 1 }}>
                        <span
                          style={{
                            flexShrink: 0,
                            padding: '6px 14px',
                            borderRadius: 10,
                            fontFamily: mono,
                            fontSize: 21,
                            fontWeight: 700,
                            background: row.isDefault ? '#e4e4e7' : '#dbeafe',
                            color: row.isDefault ? '#18181b' : '#2563eb',
                          }}
                        >
                          {row.badge}
                        </span>
                        <span
                          style={{
                            fontSize: 23,
                            color: active ? '#18181b' : '#71717a',
                            fontWeight: active ? 600 : 400,
                            whiteSpace: 'nowrap',
                            overflow: 'hidden',
                            textOverflow: 'ellipsis',
                          }}
                        >
                          {row.description}
                        </span>
                      </div>
                      <span style={{ flexShrink: 0, fontFamily: mono, fontSize: 20, color: active ? '#2563eb' : '#a1a1aa', fontWeight: active ? 700 : 500 }}>
                        {active ? '↵' : (row.alias ?? '')}
                      </span>
                    </div>
                  )
                })}
              </div>

              <div
                style={{
                  padding: '14px 28px',
                  borderTop: '1px solid #f4f4f5',
                  background: '#fafafa',
                  fontFamily: mono,
                  fontSize: 19,
                  color: '#a1a1aa',
                }}
              >
                {footerHint}
              </div>
            </>
          )}
    </div>
  )
}
