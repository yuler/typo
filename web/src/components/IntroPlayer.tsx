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

export default function IntroPlayer({ locale }: { locale: Locale }) {
  const playerRef = useRef<PlayerRef>(null)

  const assets = useMemo<IntroAssets>(
    () => ({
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
      muted: false,
    }),
    [locale, assets],
  )

  useEffect(() => {
    const id = requestAnimationFrame(() => {
      try {
        playerRef.current?.play()
      }
      catch {
        // Browser may block autoplay; user can click play in Player controls.
      }
    })
    return () => cancelAnimationFrame(id)
  }, [locale])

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
      numberOfSharedAudioTags={10}
      acknowledgeRemotionLicense
      style={{
        width: '100%',
        height: '100%',
        aspectRatio: `${WIDTH} / ${HEIGHT}`,
      }}
    />
  )
}
