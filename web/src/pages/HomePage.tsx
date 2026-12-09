import type { Locale } from '@/lib/i18n'
import { FeatureGrid } from '@/components/FeatureGrid'
import { Hero } from '@/components/Hero'
import { Testimonials } from '@/components/Testimonials'

export function HomePage({ locale }: { locale: Locale }) {
  return (
    <main>
      <Hero locale={locale} />
      <FeatureGrid locale={locale} />
      <Testimonials locale={locale} />
    </main>
  )
}
