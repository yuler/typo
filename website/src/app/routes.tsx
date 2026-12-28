import type { RouteObject } from 'react-router'
import { Outlet } from 'react-router'
import { AppShell } from './components/AppShell'
import { identityLoader } from './loaders'
import { APP_PATHS } from './paths'
import { AdminPage, adminLoader } from './pages/AdminPage'
import { DashboardPage, dashboardLoader } from './pages/DashboardPage'
import { DevicePage, deviceAction, deviceLoader } from './pages/DevicePage'
import { LoginPage, loginLoader } from './pages/LoginPage'
import { NotFoundPage, RouteErrorPage } from './pages/NotFoundPage'
import { OnboardingPage, onboardingAction } from './pages/OnboardingPage'
import { SessionsPage, sessionsAction, sessionsLoader } from './pages/SessionsPage'

const path = (p: string) => p.slice(1)

/** Account app routes. Marketing paths never reach this bundle (see marketing-routes.ts). */
export const routes: RouteObject[] = [
  {
    path: '/',
    element: <Outlet />,
    errorElement: <RouteErrorPage />,
    hydrateFallbackElement: <></>,
    children: [
      { path: path(APP_PATHS.login), loader: loginLoader, element: <LoginPage /> },
      {
        id: 'identity',
        loader: identityLoader,
        children: [
          { path: path(APP_PATHS.device), loader: deviceLoader, action: deviceAction, element: <DevicePage /> },
          { path: path(APP_PATHS.onboarding), action: onboardingAction, element: <OnboardingPage /> },
          {
            element: <AppShell />,
            children: [
              {
                errorElement: <RouteErrorPage />,
                children: [
                  { path: path(APP_PATHS.admin), loader: adminLoader, element: <AdminPage /> },
                  { path: ':slug', loader: dashboardLoader, element: <DashboardPage /> },
                  { path: ':slug/sessions', loader: sessionsLoader, action: sessionsAction, element: <SessionsPage /> },
                ],
              },
            ],
          },
        ],
      },
      { path: '*', element: <NotFoundPage /> },
    ],
  },
]
