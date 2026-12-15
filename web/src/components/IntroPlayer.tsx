import type { PlayerRef } from '@remotion/player'
import type { IntroAssets } from '../../../tools/intro-video/src/context'
import type { IntroProps } from '../../../tools/intro-video/src/Intro'
import type { Locale } from '@/lib/i18n'
import { Player } from '@remotion/player'
import { useEffect, useMemo, useRef } from 'react'
import clickUrl from '../../../tools/intro-video/public/audio/click.wav?url'
import musicUrl from '../../../tools/intro-video/public/audio/music.wav?url'
import popUrl from '../../../tools/intro-video/public/audio/pop.wav?url'
import typingUrl from '../../../tools/intro-video/public/audio/typing.wav?url'
import whooshUrl from '../../../tools/intro-video/public/audio/whoosh.wav?url'
import zhVoiceUrl from '../../../tools/intro-video/public/voice.wav?url'
import { Intro, INTRO_FRAMES } from '../../../tools/intro-video/src/Intro'
import { FPS, HEIGHT, WIDTH } from '../../../tools/intro-video/src/theme'

const SHARED_SFX = {
  click: clickUrl,
  whoosh: whooshUrl,
  pop: popUrl,
  typing: typingUrl,
}

export interface IntroPlayerProps {
  locale: Locale
  mode: 'preview' | 'theater'
  paused?: boolean
}

export default function IntroPlayer({ locale, mode, paused = false }: IntroPlayerProps) {
  const playerRef = useRef<PlayerRef>(null)
  const isPreview = mode === 'preview'

  const assets = useMemo<IntroAssets>(
    () => ({
      logo: '/favicon.svg',
      music: musicUrl,
      voice: locale === 'zh' ? zhVoiceUrl : undefined,
      sfx: SHARED_SFX,
    }),
    [locale],
  )

  const inputProps = useMemo<IntroProps>(
    () => ({
      locale,
      assets,
      muted: isPreview,
    }),
    [locale, assets, isPreview],
  )

  useEffect(() => {
    const player = playerRef.current
    if (!player)
      return

    if (isPreview) {
      if (paused) {
        player.pause()
      }
      else {
        player.play()
      }
    }
    else {
      const id = requestAnimationFrame(() => {
        try {
          player.play()
        }
        catch {
          // Browser may block autoplay; user can click play in Player controls.
        }
      })
      return () => cancelAnimationFrame(id)
    }
  }, [isPreview, paused, locale])

  return (
    <Player
      ref={playerRef}
      key={`${mode}-${locale}`}
      component={Intro}
      inputProps={inputProps}
      durationInFrames={INTRO_FRAMES}
      fps={FPS}
      compositionWidth={WIDTH}
      compositionHeight={HEIGHT}
      loop={isPreview}
      autoPlay={!isPreview || !paused}
      controls={!isPreview}
      clickToPlay={!isPreview}
      spaceKeyToPlayOrPause={!isPreview}
      initiallyMuted={isPreview}
      acknowledgeRemotionLicense
      style={{
        width: '100%',
        height: '100%',
        aspectRatio: `${WIDTH} / ${HEIGHT}`,
      }}
    />
  )
}
