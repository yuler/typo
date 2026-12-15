import type * as React from 'react'
import { mono, sans } from '../theme'

export interface TrayRecentItem {
  badge: string
  text: string
  time: string
  isDefault?: boolean
}

interface TrayPopoverProps {
  readyLabel: string
  providerLabel: string
  refineLabel: string
  quickPickLabel: string
  stats: Array<{ value: string, label: string }>
  recentTitle: string
  recent: TrayRecentItem[]
  footerLinks: Array<{ label: string, shortcut: string }>
}

const KeyBox: React.FC<{ children: string }> = ({ children }) => (
  <span
    style={{
      display: 'inline-flex',
      alignItems: 'center',
      justifyContent: 'center',
      width: 44,
      height: 44,
      borderRadius: 11,
      background: '#ffffff',
      border: '1px solid #e4e4e7',
      boxShadow: '0 2px 6px rgba(15,23,42,0.06)',
      fontFamily: mono,
      fontSize: 22,
      fontWeight: 700,
      color: '#18181b',
    }}
  >
    {children}
  </span>
)

export const TrayPopover: React.FC<TrayPopoverProps> = ({
  readyLabel,
  providerLabel,
  refineLabel,
  quickPickLabel,
  stats,
  recentTitle,
  recent,
  footerLinks,
}) => (
  <div style={{ position: 'relative', width: 640, fontFamily: sans }}>
    {/* Top popover caret */}
    <div
      style={{
        position: 'absolute',
        top: -12,
        left: '50%',
        transform: 'translateX(-50%) rotate(45deg)',
        width: 24,
        height: 24,
        background: '#ffffff',
        borderLeft: '1px solid #e4e4e7',
        borderTop: '1px solid #e4e4e7',
      }}
    />

    <div
      style={{
        position: 'relative',
        borderRadius: 28,
        background: '#ffffff',
        border: '1px solid #e4e4e7',
        boxShadow: '0 40px 100px rgba(15, 23, 42, 0.2), 0 8px 24px rgba(15, 23, 42, 0.08)',
        padding: 28,
        display: 'flex',
        flexDirection: 'column',
        gap: 24,
      }}
    >
      {/* Header */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
          <div
            style={{
              width: 48,
              height: 48,
              borderRadius: 13,
              background: '#007aff',
              color: '#ffffff',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontSize: 26,
              fontWeight: 800,
            }}
          >
            T
          </div>
          <span style={{ fontSize: 28, fontWeight: 700, color: '#18181b', letterSpacing: '-0.02em' }}>typo</span>
          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 7, fontSize: 21, fontWeight: 600, color: '#22c55e' }}>
            <span style={{ width: 9, height: 9, borderRadius: 99, background: '#22c55e' }} />
            {readyLabel}
          </span>
        </div>
        <div
          style={{
            padding: '10px 18px',
            borderRadius: 999,
            background: '#f4f4f5',
            color: '#3f3f46',
            fontSize: 20,
            fontWeight: 600,
          }}
        >
          {providerLabel}
          {' '}
          ▾
        </div>
      </div>

      {/* Shortcuts card */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: '1fr 1fr',
          gap: 16,
          padding: '22px 20px',
          borderRadius: 20,
          background: '#f4f4f5',
          textAlign: 'center',
        }}
      >
        <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 10 }}>
          <div style={{ display: 'flex', gap: 8 }}>
            <KeyBox>⇧</KeyBox>
            <KeyBox>⌘</KeyBox>
            <KeyBox>X</KeyBox>
          </div>
          <span style={{ fontSize: 19, color: '#71717a', fontWeight: 500 }}>{refineLabel}</span>
        </div>
        <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 10 }}>
          <div style={{ display: 'flex', gap: 8 }}>
            <KeyBox>⇧</KeyBox>
            <KeyBox>⌘</KeyBox>
            <KeyBox>/</KeyBox>
          </div>
          <span style={{ fontSize: 19, color: '#71717a', fontWeight: 500 }}>{quickPickLabel}</span>
        </div>
      </div>

      {/* Stats */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', textAlign: 'center', padding: '4px 0' }}>
        {stats.map(stat => (
          <div key={stat.label}>
            <div style={{ fontSize: 34, fontWeight: 800, color: '#18181b', letterSpacing: '-0.02em', fontVariantNumeric: 'tabular-nums' }}>
              {stat.value}
            </div>
            <div style={{ fontSize: 18, color: '#71717a', marginTop: 2 }}>{stat.label}</div>
          </div>
        ))}
      </div>

      {/* Recent */}
      <div>
        <div style={{ fontSize: 16, fontWeight: 700, letterSpacing: '0.1em', color: '#a1a1aa', marginBottom: 12 }}>
          {recentTitle}
        </div>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          {recent.map((item, idx) => (
            <div
              key={idx}
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 12,
                padding: '6px 0',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: 12, minWidth: 0, flex: 1 }}>
                <span
                  style={{
                    flexShrink: 0,
                    padding: '4px 12px',
                    borderRadius: 9,
                    fontFamily: mono,
                    fontSize: 17,
                    fontWeight: 700,
                    background: item.isDefault ? '#f4f4f5' : '#dbeafe',
                    color: item.isDefault ? '#52525b' : '#2563eb',
                  }}
                >
                  {item.badge}
                </span>
                <span
                  style={{
                    fontSize: 20,
                    color: '#27272a',
                    whiteSpace: 'nowrap',
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                  }}
                >
                  {item.text}
                </span>
              </div>
              <span style={{ flexShrink: 0, fontFamily: mono, fontSize: 17, color: '#a1a1aa' }}>{item.time}</span>
            </div>
          ))}
        </div>
      </div>

      {/* Footer */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          borderTop: '1px solid #f4f4f5',
          paddingTop: 18,
          fontSize: 19,
          color: '#52525b',
          fontWeight: 500,
        }}
      >
        {footerLinks.map(link => (
          <span key={link.label}>
            {link.label}
            {' '}
            <span style={{ color: '#a1a1aa', fontFamily: mono, fontSize: 17 }}>{link.shortcut}</span>
          </span>
        ))}
      </div>
    </div>
  </div>
)
