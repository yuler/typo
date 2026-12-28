import type { ReactNode } from 'react'
import { BrandLogo } from '@/components/BrandLogo'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card'
import { cn } from '@/lib/utils'

/** Full-page centered card for the signed-out / pre-account pages (login, onboarding, device). */
export function CenteredCard({
  title,
  description,
  icon,
  className,
  children,
}: {
  title: ReactNode
  description?: ReactNode
  icon?: ReactNode
  className?: string
  children: ReactNode
}) {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-8 p-4">
      <a href="/" className="rounded-md outline-offset-4 transition-opacity hover:opacity-85" aria-label="typo">
        <BrandLogo className="h-6 w-auto" />
      </a>
      <Card className={cn('w-full max-w-sm text-center', className)}>
        <CardHeader className="justify-items-center">
          {icon && <div className="mb-2 flex rounded-full bg-muted p-4 text-muted-foreground">{icon}</div>}
          <CardTitle className="text-xl font-bold tracking-tight">{title}</CardTitle>
          {description && <CardDescription>{description}</CardDescription>}
        </CardHeader>
        <CardContent>{children}</CardContent>
      </Card>
    </main>
  )
}

export function FormError({ children }: { children?: ReactNode }) {
  if (!children)
    return null
  return <p role="alert" className="text-sm text-red-500 dark:text-red-400">{children}</p>
}
