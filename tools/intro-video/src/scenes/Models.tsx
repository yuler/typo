import { AbsoluteFill, spring, useCurrentFrame, useVideoConfig } from 'remotion'
import { fadeOut, Words } from '../components'
import { useIntro } from '../context'
import { MacMenuBar } from '../devices/MacMenuBar'
import { TrayPopover } from '../devices/TrayPopover'
import { Sfx } from '../sound'
import { sec } from '../theme'

export const MODELS_FRAMES = sec(4.2)

export function Models() {
  const frame = useCurrentFrame()
  const { fps } = useVideoConfig()
  const { copy } = useIntro()

  const trayIn = spring({ frame: frame - 10, fps, config: { damping: 16, stiffness: 160 } })

  return (
    <AbsoluteFill style={{ opacity: fadeOut(frame, MODELS_FRAMES, 14) }}>
      <MacMenuBar appName="typo" typoActive />
      <Sfx name="pop" at={10} volume={0.65} />

      <div
        style={{
          position: 'absolute',
          inset: 0,
          paddingTop: 90,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 96,
        }}
      >
        <div style={{ maxWidth: 680 }}>
          <Words text={copy.trayHeadline} size={74} delay={2} accent={copy.trayAccent} />
        </div>

        <div
          style={{
            opacity: Math.min(1, trayIn),
            transform: `translateY(${(1 - trayIn) * -36}px) scale(${0.94 + 0.06 * trayIn})`,
          }}
        >
          <TrayPopover
            readyLabel={copy.trayReady}
            providerLabel={copy.trayProvider}
            refineLabel={copy.trayRefineLabel}
            quickPickLabel={copy.trayQuickPickLabel}
            stats={copy.trayStats}
            recentTitle={copy.trayRecentTitle}
            recent={copy.trayRecent}
            footerLinks={copy.trayFooter}
          />
        </div>
      </div>
    </AbsoluteFill>
  )
}
