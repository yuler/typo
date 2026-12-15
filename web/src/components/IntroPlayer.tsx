import type { PlayerRef } from '@remotion/player'
import type { IntroAssets } from '../../../tools/intro-video/src/context'
import type { IntroProps } from '../../../tools/intro-video/src/Intro'
import type { Locale } from '@/lib/i18n'
import { Player } from '@remotion/player'
import { useEffect, useMemo, useRef, useState } from 'react'
import clickUrl from '../../../tools/intro-video/public/audio/click.wav?url'
import musicUrl from '../../../tools/intro-video/public/audio/music.wav?url'
import popUrl from '../../../tools/intro-video/public/audio/pop.wav?url'
import typingUrl from '../../../tools/intro-video/public/audio/typing.wav?url'
import whooshUrl from '../../../tools/intro-video/public/audio/whoosh.wav?url'
import zhVoiceUrl from '../../../tools/intro-video/public/voice.wav?url'
import { Intro, INTRO_FRAMES } from '../../../tools/intro-video/src/Intro'
import { FPS, HEIGHT, WIDTH } from '../../../tools/intro-video/src/theme'

const blobCache = new Map<string, string>()
const inflight = new Map<string, Promise<string>>()

function preloadAudioUrl(url: string): Promise<string> {
  const cached = blobCache.get(url)
  if (cached)
    return Promise.resolve(cached)
  const pending = inflight.get(url)
  if (pending)
    return pending

  const task = (async () => {
    const controller = new AbortController()
    const timer = window.setTimeout(() => controller.abort(), 6000)
    try {
      const res = await fetch(url, { signal: controller.signal })
      if (!res.ok)
        return url
      const blob = await res.blob()
      const objectUrl = URL.createObjectURL(blob)
      blobCache.set(url, objectUrl)
      return objectUrl
    }
    catch {
      return url
    }
    finally {
      window.clearTimeout(timer)
      inflight.delete(url)
    }
  })()

  inflight.set(url, task)
  return task
}

function getCachedAssets(locale: Locale): IntroAssets | null {
  const music = blobCache.get(musicUrl)
  const click = blobCache.get(clickUrl)
  const whoosh = blobCache.get(whooshUrl)
  const pop = blobCache.get(popUrl)
  const typing = blobCache.get(typingUrl)
  const voice = locale === 'zh' ? blobCache.get(zhVoiceUrl) : undefined

  if (!music || !click || !whoosh || !pop || !typing)
    return null
  if (locale === 'zh' && !voice)
    return null

  return {
    music,
    voice,
    sfx: { click, whoosh, pop, typing },
  }
}

export default function IntroPlayer({ locale }: { locale: Locale }) {
  const playerRef = useRef<PlayerRef>(null)
  const [assets, setAssets] = useState<IntroAssets | null>(() => getCachedAssets(locale))

  useEffect(() => {
    const cached = getCachedAssets(locale)
    if (cached) {
      setAssets(cached)
      return
    }

    let cancelled = false
    Promise.all([
      preloadAudioUrl(musicUrl),
      preloadAudioUrl(clickUrl),
      preloadAudioUrl(whooshUrl),
      preloadAudioUrl(popUrl),
      preloadAudioUrl(typingUrl),
      locale === 'zh' ? preloadAudioUrl(zhVoiceUrl) : Promise.resolve(undefined),
    ]).then(([music, click, whoosh, pop, typing, voice]) => {
      if (cancelled)
        return
      setAssets({
        music,
        voice,
        sfx: { click, whoosh, pop, typing },
      })
    })

    return () => {
      cancelled = true
    }
  }, [locale])

  const inputProps = useMemo<IntroProps>(
    () => ({
      locale,
      assets: assets ?? undefined,
      muted: false,
    }),
    [locale, assets],
  )

  useEffect(() => {
    if (!assets)
      return
    const id = requestAnimationFrame(() => {
      try {
        playerRef.current?.play()
      }
      catch {
        // Browser may block autoplay; user can click play in Player controls.
      }
    })
    return () => cancelAnimationFrame(id)
  }, [locale, assets])

  if (!assets) {
    return (
      <div className="flex size-full items-center justify-center bg-zinc-950 text-zinc-400">
        <div className="h-6 w-6 animate-spin rounded-full border-2 border-zinc-700 border-t-zinc-200" />
      </div>
    )
  }

  return (
    <Player
      ref={playerRef}
      key={locale}
      component={Intro}
      inputProps={inputProps}
      durationInFrames={INTRO_FRAMES}
      fps={FPS}
      compositionWidth={WIDTH}
      compositionHeight={HEIGHT}
      autoPlay
      controls
      clickToPlay
      spaceKeyToPlayOrPause
      numberOfSharedAudioTags={16}
      acknowledgeRemotionLicense
      style={{
        width: '100%',
        height: '100%',
        aspectRatio: `${WIDTH} / ${HEIGHT}`,
      }}
    />
  )
}
