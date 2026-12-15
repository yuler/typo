import { AbsoluteFill, spring, useCurrentFrame, useVideoConfig } from 'remotion'
import { fadeOut, progress, Words } from '../components'
import { useIntro } from '../context'
import { MacMenuBar } from '../devices/MacMenuBar'
import { MacWindow } from '../devices/MacWindow'
import { NotchIndicator } from '../devices/NotchIndicator'
import { QuickPick } from '../devices/QuickPick'
import { Selectable } from '../devices/Selectable'
import { Sfx } from '../sound'
import { color, sans, sec } from '../theme'

const PICK_IN = sec(0.7)
const TYPE_QUERY = sec(1.35)
const RUN_AT = sec(2.9)
const RESULT_AT = sec(4.4)
export const SLASH_FRAMES = sec(7.4)

export function Slash() {
  const frame = useCurrentFrame()
  const { fps } = useVideoConfig()
  const { copy } = useIntro()

  const winIn = spring({ frame: frame - 4, fps, config: { damping: 18 } })
  const pickIn = spring({ frame: frame - PICK_IN, fps, config: { damping: 16, stiffness: 170 } })

  const queryChars = Array.from(copy.quickPickQuery)
  const queryLen = Math.floor(progress(frame, TYPE_QUERY, sec(1.1)) * queryChars.length)
  const query = frame >= TYPE_QUERY ? queryChars.slice(0, queryLen).join('') : ''

  const isRunning = frame >= RUN_AT && frame < RESULT_AT
  const hasResult = frame >= RESULT_AT
  const notchState = isRunning ? 'working' : hasResult ? 'done' : 'idle'
  const notchLabel = isRunning
    ? copy.processingLabel
    : hasResult
      ? copy.quickPickDoneLabel
      : copy.trayReady
  const elapsed = Math.max(0.1, (frame - RUN_AT) / fps)

  const selected = progress(frame, sec(0.15), sec(0.45))

  return (
    <AbsoluteFill style={{ opacity: fadeOut(frame, SLASH_FRAMES, 14) }}>
      <MacMenuBar appName="Safari" typoActive={frame >= PICK_IN} />
      <NotchIndicator state={notchState} label={notchLabel} elapsedSeconds={elapsed} />

      <Sfx name="whoosh" at={0} />
      <Sfx name="click" at={PICK_IN} volume={0.6} />
      <Sfx name="typing" at={TYPE_QUERY} frames={sec(1.1)} volume={0.6} />
      <Sfx name="click" at={RUN_AT} />
      <Sfx name="pop" at={RESULT_AT} />

      <AbsoluteFill style={{ alignItems: 'center', top: 158 }}>
        <Words text={copy.quickPickHeadline} size={56} delay={4} stagger={3} accent={copy.quickPickAccent} />
      </AbsoluteFill>

      {/* Background Browser / Doc Window with Unfamiliar English Phrase */}
      <div
        style={{
          position: 'absolute',
          left: 360,
          top: 256,
          opacity: winIn * (frame >= PICK_IN ? 0.5 : 1),
          transform: `translateY(${(1 - winIn) * 50}px)`,
        }}
      >
        <MacWindow title="Safari" width={1200} height={240}>
          <Selectable
            text={copy.quickPickDraft}
            selected={selected}
            flash={0}
            style={{
              position: 'absolute',
              inset: 0,
              padding: '48px 56px',
              fontFamily: sans,
              fontSize: 34,
              lineHeight: 1.55,
              color: color.text,
            }}
          />
        </MacWindow>
      </div>

      {/* macOS Quick Pick -> Result Popover (replace / copy / discard) */}
      {frame >= PICK_IN && (
        <div
          style={{
            position: 'absolute',
            left: 0,
            right: 0,
            top: 345,
            display: 'flex',
            justifyContent: 'center',
            zIndex: 20,
            opacity: pickIn,
            transform: `translateY(${(1 - pickIn) * 40}px) scale(${0.94 + 0.06 * pickIn})`,
          }}
        >
          <QuickPick
            query={query}
            placeholder={copy.quickPickPlaceholder}
            sourceBadge={copy.quickPickSource}
            rows={copy.quickPickRows}
            selectedIndex={0}
            footerHint={copy.quickPickFooter}
            result={hasResult
              ? {
                  title: copy.quickPickResultTitle,
                  body: copy.quickPickResult,
                  replaceLabel: copy.quickPickReplace,
                  copyLabel: copy.quickPickCopy,
                  discardLabel: copy.quickPickDiscard,
                }
              : undefined}
          />
        </div>
      )}
    </AbsoluteFill>
  )
}
