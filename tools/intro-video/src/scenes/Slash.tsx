import { AbsoluteFill, spring, useCurrentFrame, useVideoConfig } from 'remotion'
import { fadeOut, progress, Words } from '../components'
import { useIntro } from '../context'
import { MacMenuBar } from '../devices/MacMenuBar'
import { MacWindow } from '../devices/MacWindow'
import { QuickPick } from '../devices/QuickPick'
import { Selectable } from '../devices/Selectable'
import { Sfx } from '../sound'
import { color, sans, sec } from '../theme'

const PICK_IN = sec(0.75)
const MOVE_1 = sec(1.65)
const MOVE_2 = sec(2.35)
const TYPE_QUERY = sec(2.8)
const RUN_AT = sec(3.85)
const RESULT_AT = sec(4.55)
export const SLASH_FRAMES = sec(6.8)

export function Slash() {
  const frame = useCurrentFrame()
  const { fps } = useVideoConfig()
  const { copy } = useIntro()

  const winIn = spring({ frame: frame - 4, fps, config: { damping: 18 } })
  const pickIn = spring({ frame: frame - PICK_IN, fps, config: { damping: 16, stiffness: 170 } })
  const pickOut = 1 - progress(frame, RUN_AT, 12)

  const selectedIndex = frame >= MOVE_2 ? 2 : frame >= MOVE_1 ? 1 : 0
  const queryChars = Array.from(copy.quickPickQuery)
  const queryLen = Math.floor(progress(frame, TYPE_QUERY, sec(0.7)) * queryChars.length)
  const query = frame >= TYPE_QUERY ? queryChars.slice(0, queryLen).join('') : ''

  const done = frame >= RESULT_AT
  const text = done ? copy.quickPickResult : copy.quickPickDraft
  const selected = done ? 0 : progress(frame, sec(0.2), sec(0.4))
  const flash = done ? 1 - progress(frame, RESULT_AT + 24, 42) : 0

  return (
    <AbsoluteFill style={{ opacity: fadeOut(frame, SLASH_FRAMES, 14) }}>
      <MacMenuBar appName={copy.chatTitle} typoActive={frame >= PICK_IN && frame < RESULT_AT} />

      <Sfx name="whoosh" at={0} />
      <Sfx name="click" at={PICK_IN} volume={0.6} />
      <Sfx name="click" at={MOVE_1} volume={0.4} />
      <Sfx name="click" at={MOVE_2} volume={0.4} />
      <Sfx name="typing" at={TYPE_QUERY} frames={sec(0.7)} volume={0.6} />
      <Sfx name="click" at={RUN_AT} />
      <Sfx name="pop" at={RESULT_AT} />

      <AbsoluteFill style={{ alignItems: 'center', top: 96 }}>
        <Words text={copy.quickPickHeadline} size={58} delay={4} stagger={3} accent={copy.quickPickAccent} />
      </AbsoluteFill>

      {/* Background WeChat / App Window */}
      <div
        style={{
          position: 'absolute',
          left: 360,
          top: 230,
          opacity: winIn * (frame >= PICK_IN && frame < RUN_AT ? 0.55 : 1),
          transform: `translateY(${(1 - winIn) * 60}px)`,
        }}
      >
        <MacWindow title={copy.chatTitle} width={1200} height={310}>
          <Selectable
            text={text}
            selected={selected}
            flash={flash}
            style={{
              position: 'absolute',
              inset: 0,
              padding: '54px 56px',
              fontFamily: sans,
              fontSize: 36,
              lineHeight: 1.6,
              color: color.text,
            }}
          />
        </MacWindow>
      </div>

      {/* macOS Quick Pick Popover (Screenshot 1) */}
      {frame >= PICK_IN && pickOut > 0.01 && (
        <div
          style={{
            position: 'absolute',
            left: 0,
            right: 0,
            top: 295,
            display: 'flex',
            justifyContent: 'center',
            zIndex: 20,
            opacity: Math.min(pickIn, pickOut),
            transform: `translateY(${(1 - pickIn) * 44}px) scale(${0.94 + 0.06 * pickIn})`,
          }}
        >
          <QuickPick
            query={query}
            placeholder={copy.quickPickPlaceholder}
            sourceBadge={copy.quickPickSource}
            rows={copy.quickPickRows}
            selectedIndex={selectedIndex}
            footerHint={copy.quickPickFooter}
          />
        </div>
      )}
    </AbsoluteFill>
  )
}
