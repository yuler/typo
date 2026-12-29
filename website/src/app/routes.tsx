import type { RouteObject } from 'react-router'
import { Outlet } from 'react-router'
import { AppShell } from './components/AppShell'
import { identityLoader } from './loaders'
import { adminLoader, AdminPage } from './pages/AdminPage'
import { dashboardLoader, DashboardPage } from './pages/DashboardPage'
import { deviceAction, deviceLoader, DevicePage } from './pages/DevicePage'
import { loginLoader, LoginPage } from './pages/LoginPage'
import { NotFoundPage, RouteErrorPage } from './pages/NotFoundPage'
import { onboardingAction, OnboardingPage } from './pages/OnboardingPage'
import { sessionsAction, sessionsLoader, SessionsPage } from './pages/SessionsPage'
import { APP_PATHS } from './paths'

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
