import { AbsoluteFill, interpolate, Sequence, spring, useCurrentFrame, useVideoConfig } from 'remotion'
import { clamp, fadeOut, Keycap, progress, Words } from '../components'
import { useIntro } from '../context'
import { MacMenuBar } from '../devices/MacMenuBar'
import { MacWindow } from '../devices/MacWindow'
import { MailPane } from '../devices/MailPane'
import { NotchIndicator } from '../devices/NotchIndicator'
import { Sfx, Voice } from '../sound'
import { sec } from '../theme'

export const VOICE_SECONDS = 3.5

const TYPE_START = sec(0.35)
const TYPE_FRAMES = sec(1.6)
const SELECT = sec(2.2)
const KEY_AT = (i: number) => sec(2.75) + i * sec(0.18)
const PRESS = sec(3.45)
const SHOW_NOTCH = sec(3.6)
const RESULT = sec(5.6)
const HIDE_NOTCH = sec(7.3)
export const VOICE_AT = sec(2.1)
export const REFINE_FRAMES = sec(8.2)

const WIN = { left: 360, top: 270, width: 1200, height: 590 }
const DOCK_TOP = 900

export function Refine() {
  const frame = useCurrentFrame()
  const { fps } = useVideoConfig()
  const { copy } = useIntro()

  const draftChars = Array.from(copy.draft)
  const charsPerFrame = draftChars.length / TYPE_FRAMES
  const winIn = spring({ frame, fps, config: { damping: 18 } })
  const typed = Math.floor(Math.max(0, frame - TYPE_START) * charsPerFrame)
  const done = frame >= RESULT
  const text = done ? copy.polished : draftChars.slice(0, typed).join('')
  const selected = done ? 0 : progress(frame, SELECT, sec(0.45))
  const flash = done ? 1 - progress(frame, RESULT + 28, 45) : 0

  const pressed = interpolate(frame, [PRESS - 4, PRESS, PRESS + 10, PRESS + 18], [0, 1, 1, 0], clamp)
  const keysOut = 1 - progress(frame, SHOW_NOTCH - 6, 12)

  const elapsed = Math.max(0.1, (frame - SHOW_NOTCH) / fps)
  const notchState = frame < SHOW_NOTCH || frame >= HIDE_NOTCH
    ? 'idle'
    : done
      ? 'done'
      : 'working'
  const notchLabel = notchState === 'working'
    ? copy.processingLabel
    : notchState === 'done'
      ? copy.doneLabel
      : copy.trayReady

  return (
    <AbsoluteFill style={{ opacity: fadeOut(frame, REFINE_FRAMES, 14) }}>
      <MacMenuBar appName={copy.mailTitle} typoActive={notchState !== 'idle'} />
      <NotchIndicator state={notchState} label={notchLabel} elapsedSeconds={elapsed} />

      <Sfx name="whoosh" at={0} />
      <Sfx name="typing" at={TYPE_START} frames={TYPE_FRAMES} />
      <Sfx name="click" at={SELECT} volume={0.5} />
      {copy.keys.map((key, i) => <Sfx key={key} name="click" at={KEY_AT(i)} volume={0.35} />)}
      <Sfx name="click" at={PRESS} />
      <Sfx name="whoosh" at={SHOW_NOTCH - 4} volume={0.5} />
      <Voice at={VOICE_AT} />
      <Sfx name="pop" at={RESULT} />

      <Sequence durationInFrames={RESULT} layout="none">
        <AbsoluteFill style={{ alignItems: 'center', top: 166, opacity: fadeOut(frame, RESULT) }}>
          <Words text={copy.select} size={60} delay={4} stagger={3} accent={copy.selectAccent} />
        </AbsoluteFill>
      </Sequence>
      <Sequence from={RESULT} durationInFrames={REFINE_FRAMES - RESULT} layout="none">
        <AbsoluteFill style={{ alignItems: 'center', top: 166, opacity: fadeOut(frame - RESULT, REFINE_FRAMES - RESULT) }}>
          <Words text={copy.refined} size={60} delay={4} stagger={3} accent={copy.refinedAccent} />
        </AbsoluteFill>
      </Sequence>

      <div
        style={{
          position: 'absolute',
          left: WIN.left,
          top: WIN.top,
          opacity: winIn,
          transform: `perspective(1800px) translateY(${(1 - winIn) * 110}px) rotateX(${(1 - winIn) * 10}deg)`,
        }}
      >
        <MacWindow title={copy.mailTitle} width={WIN.width} height={WIN.height}>
          <MailPane text={text} selected={selected} flash={flash} />
        </MacWindow>
      </div>

      <div style={{ position: 'absolute', left: 0, right: 0, top: DOCK_TOP - 10, display: 'flex', justifyContent: 'center', gap: 22, opacity: keysOut }}>
        {copy.keys.map((key, i) => <Keycap key={key} label={key} at={KEY_AT(i)} pressed={pressed} />)}
      </div>
    </AbsoluteFill>
  )
}
