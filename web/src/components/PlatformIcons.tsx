export function PlatformIcon({ platform, className = 'w-6 h-6' }: { platform: string, className?: string }) {
  if (platform === 'macos') {
    return (
      <svg viewBox="0 0 24 24" fill="currentColor" className={className} aria-hidden="true">
        <path d="M17.05 20.28c-.98.95-2.05.8-3.08.35-1.09-.46-2.09-.48-3.24 0-1.44.62-2.2.44-3.06-.35C2.79 15.25 3.51 7.59 9.05 7.31c1.35.07 2.29.74 3.08.75.9-.01 2.1-.81 3.61-.69 1.53.15 2.59.81 3.27 1.81-3.13 1.88-2.58 6.07.5 7.15-.65 1.63-1.52 3.25-2.46 3.95zM12.03 7.25c-.21-2.44 1.83-4.54 4.14-4.75.22 2.1-1.78 4.67-4.14 4.75z" />
      </svg>
    )
  }

  if (platform === 'windows') {
    return (
      <svg viewBox="0 0 24 24" fill="currentColor" className={className} aria-hidden="true">
        <path d="M0 3.449L9.75 2.1V11.7H0V3.449zm0 9.15h9.75v9.6L0 20.551V12.599zm10.65-10.65L24 0v11.7h-13.35V1.949zM24 12.599V24l-13.35-1.95V12.599H24z" />
      </svg>
    )
  }

  return (
    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" className={className} aria-hidden="true">
      <rect x="3" y="4" width="18" height="14" rx="2" />
      <path d="M7 20h10" />
      <path d="m9 9 2 2-2 2" />
      <path d="M13 13h3" />
    </svg>
  )
}
