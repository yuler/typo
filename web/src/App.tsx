import { Button } from '@base-ui/react/button'

export function App() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-6 bg-neutral-50 px-6 text-neutral-900">
      <img src="/logo.png" alt="Typo" className="h-14 w-14" />
      <div className="space-y-2 text-center">
        <h1 className="text-3xl font-semibold tracking-tight">Typo</h1>
        <p className="max-w-md text-sm text-neutral-600">
          AI-powered text refinement across desktop, CLI, and web.
        </p>
      </div>
      <Button
        type="button"
        className="rounded-lg bg-neutral-900 px-4 py-2 text-sm font-medium text-white transition hover:bg-neutral-800 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-neutral-900"
      >
        Get Started
      </Button>
    </main>
  )
}
