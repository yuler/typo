import { AbsoluteFill, useCurrentFrame } from 'remotion'
import { fadeOut, Words } from '../components'
import { useIntro } from '../context'
import { Sfx } from '../sound'
import { color, sec } from '../theme'

export const HOOK_FRAMES = sec(3)

export function Hook() {
  const frame = useCurrentFrame()
  const { copy } = useIntro()
  return (
    <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center', opacity: fadeOut(frame, HOOK_FRAMES) }}>
      <Sfx name="whoosh" at={0} />
      <Sfx name="pop" at={sec(1.05)} />
      <div style={{ textAlign: 'center', padding: '0 80px' }}>
        <Words text={copy.hook[0]} size={112} delay={6} style={{ color: color.muted }} />
        <Words text={copy.hook[1]} size={112} weight={800} delay={sec(1)} accent={copy.hookAccent} />
      </div>
    </AbsoluteFill>
  )
}
