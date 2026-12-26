import { useCopy } from '../Language'
import { useRef, useState } from 'react'
import { vibrate } from '../fx'
import { connection } from '../store'
import { Pic } from './Pic'

/** The same list as CHEERS in godot/core/room.gd. */
const EMOJI = [
  ['😂', 'laugh', 'r_lachen'],
  ['👏', 'clap', 'r_klatschen'],
  ['😱', 'gasp', 'r_schock'],
  ['🔥', 'fire', 'r_feuer'],
  ['❤️', 'heart', 'r_herz'],
  ['🧀', 'cheese', 'r_chaes'],
] as const

/** Emoji that fly over the TV, for everybody who is waiting. */
export function Cheer() {
  const { t } = useCopy()
  const [sent, setSent] = useState<{ id: number; e: string }[]>([])
  const count = useRef(0)
  return (
    <div className="cheer" role="group" aria-label={t('cheer')}>
      {EMOJI.map(([e, name, face]) => (
        <button
          key={e}
          aria-label={t(name)}
          onClick={() => {
            connection.cheer(e)
            vibrate(12)
            setSent((s) => [...s.slice(-7), { id: ++count.current, e }])
          }}
        >
          <Pic e={face} />
          {sent.filter((s) => s.e === e).map((s) => <i key={s.id} aria-hidden="true"><Pic e={face} /></i>)}
        </button>
      ))}
    </div>
  )
}
