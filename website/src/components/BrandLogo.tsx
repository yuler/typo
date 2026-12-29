export function BrandLogo({ className = 'h-6 w-auto' }: { className?: string }) {
  return (
    <span className="inline-flex items-center">
      <img
        src="/brand-light.svg"
        alt="typo"
        className={`block dark:hidden ${className}`}
        decoding="async"
      />
      <img
        src="/brand-dark.svg"
        alt="typo"
        className={`hidden dark:block ${className}`}
        decoding="async"
      />
    </span>
  )
}
