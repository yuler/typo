import type { Api } from '@/lib/api'
import { redirect } from 'react-router'
import { ApiError, quietApi } from '@/lib/api'
import { loginPathFor } from './paths'

/** Runs an API call for a loader/action; a 401 redirects to /login with return_to set to the requested URL. */
export async function withAuth<T>(request: Request, fn: (api: Api) => Promise<T>): Promise<T> {
  try {
    return await fn(quietApi)
  }
  catch (error) {
    if (error instanceof ApiError && error.status === 401)
      throw redirect(loginPathFor(request.url))
    throw error
  }
}

/** Identity for every signed-in route (route id `identity`). */
export function identityLoader({ request }: { request: Request }) {
  return withAuth(request, api => api.identity())
}
