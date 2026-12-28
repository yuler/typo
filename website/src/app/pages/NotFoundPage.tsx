import { isRouteErrorResponse, Link, useRouteError } from 'react-router'
import { buttonVariants } from '@/components/ui/button'
import { ApiError } from '@/lib/api'
import { useT } from '../i18n'

export function NotFoundPage() {
  const t = useT()
  return (
    <div className="flex flex-col items-center gap-4 py-24 text-center">
      <p className="font-mono text-sm text-muted-foreground">404</p>
      <h1 className="text-2xl font-bold tracking-tight">{t('app.not_found.title')}</h1>
      <p className="max-w-sm text-sm text-muted-foreground">{t('app.not_found.body')}</p>
      <Link to="/" reloadDocument className={buttonVariants({ variant: 'secondary' })}>{t('app.not_found.home')}</Link>
    </div>
  )
}

/** Route error boundary: unknown / forbidden resources (404, 403) look like a missing page. */
export function RouteErrorPage() {
  const t = useT()
  const error = useRouteError()
  const status = error instanceof ApiError ? error.status : isRouteErrorResponse(error) ? error.status : 0

  if (status === 403 || status === 404)
    return <NotFoundPage />

  return (
    <div className="flex flex-col items-center gap-4 py-24 text-center">
      <h1 className="text-2xl font-bold tracking-tight">{t('app.error.generic')}</h1>
      <button type="button" className={buttonVariants({ variant: 'secondary' })} onClick={() => window.location.reload()}>
        {t('app.error.retry')}
      </button>
    </div>
  )
}
