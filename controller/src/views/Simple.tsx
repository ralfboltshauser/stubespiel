import { useCopy } from '../Language'
import { Pic } from './Pic'
import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { vibrate } from '../fx'
import type { ResultView, Standing, WaitView } from '../net/protocol'

export function Wait({ view }: { view: WaitView }) {
  return (
    <div className="center">
      {view.emoji && <div className="big-emoji pop" key={view.emoji}><Pic e={view.emoji} /></div>}
      <h1 className="prompt">{view.text}</h1>
      {view.sub && <p className="sub">{view.sub}</p>}
      {!view.emoji && <div className="dots" aria-hidden="true"><i /><i /><i /></div>}
    </div>
  )
}

export function Result({ view }: { view: ResultView }) {
  const { t, pointsLabel } = useCopy()
  const medal = view.rank != null ? ['🥇', '🥈', '🥉'][view.rank - 1] : undefined
  const emoji = view.emoji ?? medal
  useEffect(() => {
    if (view.party) vibrate(200)
  }, [view.party])
  return (
    <div className="center pop">
      {view.party && <Confetti />}
      {emoji && <div className="big-emoji"><Pic e={emoji} /></div>}
      {view.rank != null && <p className="rank">{t('rank', view.rank)}</p>}
      <h1 className="prompt">{view.text}</h1>
      {view.points != null && (
        <p className="points">
          <b><Count to={view.points} /></b> {pointsLabel(view.points)}
        </p>
      )}
      {view.sub && <p className="sub note">{view.sub}</p>}
    </div>
  )
}

/** Counts up to the points just won. */
function Count({ to }: { to: number }) {
  const { show } = useCopy()
  const number = useRef<HTMLSpanElement>(null)
  useLayoutEffect(() => {
    if (!number.current || matchMedia('(prefers-reduced-motion: reduce)').matches) return
    const node = number.current
    node.textContent = show(0)
    const start = performance.now()
    let id = requestAnimationFrame(function step(now) {
      const k = Math.min(1, Math.max(0, (now - start) / 600))
      node.textContent = show(Math.round(to * (1 - (1 - k) ** 3)))
      if (k < 1) id = requestAnimationFrame(step)
    })
    return () => cancelAnimationFrame(id)
  }, [to, show])
  return <><span ref={number} aria-hidden="true">{show(to)}</span><span className="sr-only">{show(to)}</span></>
}

const PAPER = ['#f6bd4b', '#f0663f', '#58c58d', '#3f8de8', '#ef7fb0', '#f7f3ea']
function Confetti() {
  const [bits] = useState(() =>
    Array.from({ length: 44 }, (_, i) => ({
      left: `${Math.random() * 100}%`,
      background: PAPER[i % PAPER.length],
      animationDelay: `${Math.random() * 0.7}s`,
      animationDuration: `${2 + Math.random() * 1.6}s`,
      '--drift': `${Math.random() * 120 - 60}px`,
      '--turn': `${Math.random() * 1400 - 700}deg`,
    })),
  )
  return (
    <div className="confetti" aria-hidden="true">
      {bits.map((style, i) => (
        <i key={i} style={style as React.CSSProperties} />
      ))}
    </div>
  )
}

/** Place and points in the header, the same as on the TV. */
export function Score({ standing: { place, points } }: { standing: Standing }) {
  const { t, show, pointsLabel, lang } = useCopy()
  return (
    <span className="score" key={`${place}-${points}`} aria-label={`${t('rank', place)}, ${show(points)} ${pointsLabel(points)}`}>
      <span aria-hidden="true">{place === 1 ? '👑' : lang === 'de' ? `${place}.` : `#${place}`}</span>
      <b aria-hidden="true">{show(points)}</b>
    </span>
  )
}
