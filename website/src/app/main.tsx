import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import { createBrowserRouter } from 'react-router'
import { RouterProvider } from 'react-router/dom'
import { setUnauthorizedHandler } from '@/lib/api'
import { LocaleProvider } from './i18n'
import { loginPath } from './paths'
import { routes } from './routes'
import './app.css'

const router = createBrowserRouter(routes)

// Event-handler API calls (loaders/actions redirect themselves): a 401 returns to the current page after login.
setUnauthorizedHandler(() => {
  const { pathname, search } = router.state.location
  router.navigate(loginPath(`${pathname}${search}`), { replace: true })
})

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <LocaleProvider>
      <RouterProvider router={router} />
    </LocaleProvider>
  </StrictMode>,
)
