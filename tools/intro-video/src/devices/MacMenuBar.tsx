import type * as React from 'react'
import { sans } from '../theme'

interface MacMenuBarProps {
  appName?: string
  typoActive?: boolean
}

export const MacMenuBar: React.FC<MacMenuBarProps> = ({ appName = 'Mail', typoActive = false }) => (
  <div
    style={{
      position: 'absolute',
      top: 0,
      left: 0,
      right: 0,
      height: 52,
      padding: '0 28px',
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'space-between',
      background: 'rgba(24, 24, 27, 0.78)',
      backdropFilter: 'blur(18px)',
      color: '#fafafa',
      fontFamily: sans,
      fontSize: 20,
      zIndex: 10,
    }}
  >
    <div style={{ display: 'flex', alignItems: 'center', gap: 26 }}>
      <svg width={18} height={22} viewBox="0 0 170 170" fill="currentColor" aria-hidden="true">
        <path d="M150.37 130.25c-2.45 5.66-5.35 10.87-8.71 15.66-4.58 6.53-8.33 11.05-11.22 13.56-4.48 4.12-9.28 6.23-14.42 6.35-3.69 0-8.14-1.05-13.32-3.18-5.19-2.12-9.97-3.17-14.34-3.17-4.58 0-9.49 1.05-14.75 3.17-5.26 2.13-9.5 3.24-12.74 3.35-4.35.13-9.13-1.9-14.34-6.08-3.69-3.03-7.61-7.82-11.77-14.37-5.03-7.88-9.13-16.95-12.31-27.22-3.18-10.27-4.77-20.13-4.77-29.59 0-11.16 2.79-20.51 8.38-28.05 5.59-7.54 12.69-11.43 21.3-11.67 4.24 0 9.66 1.38 16.26 4.13 6.59 2.75 10.83 4.15 12.71 4.19 1.45 0 6.19-1.63 14.21-4.88 8.01-3.25 14.78-4.6 20.3-4.06 15.01 1.21 26.29 7.13 33.83 17.78-13.43 8.14-20.03 19.55-19.81 34.23.22 11.43 4.28 20.94 12.19 28.53 3.63 3.45 7.77 6.12 12.42 8.01-1 2.91-2.06 5.69-3.19 8.35zM119.22 31.01c0 8.89-3.25 17.19-9.73 24.87-7.82 9.13-17.29 14.41-27.57 13.57-.13-1.08-.2-2.21-.2-3.41 0-8.54 3.71-17.67 11.14-25.56 3.55-3.82 8.06-6.99 13.54-9.51 5.47-2.51 10.64-3.9 15.51-4.16.18 1.43.27 2.83.27 4.2z" />
      </svg>
      <span style={{ fontWeight: 700 }}>{appName}</span>
      <span style={{ opacity: 0.78 }}>File</span>
      <span style={{ opacity: 0.78 }}>Edit</span>
      <span style={{ opacity: 0.78 }}>View</span>
    </div>

    <div style={{ display: 'flex', alignItems: 'center', gap: 18 }}>
      <span style={{ opacity: 0.75, fontSize: 18 }}>📎</span>
      <div
        style={{
          width: 34,
          height: 30,
          borderRadius: 8,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          background: typoActive ? 'rgba(255, 255, 255, 0.24)' : 'transparent',
          border: '1.5px solid rgba(255, 255, 255, 0.85)',
          fontWeight: 800,
          fontSize: 17,
          letterSpacing: '-0.02em',
        }}
      >
        T
      </div>
      <span style={{ opacity: 0.78, fontSize: 18 }}>Wi-Fi</span>
      <span style={{ fontWeight: 600, fontVariantNumeric: 'tabular-nums' }}>10:24</span>
    </div>
  </div>
)
