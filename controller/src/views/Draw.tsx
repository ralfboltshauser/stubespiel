import type { Message } from '../messages'
import { useCopy } from '../Language'
import { type PointerEvent, useEffect, useRef, useState } from 'react'
import { encode, paint } from '../draw/strokes'
import type { DrawView, Stroke } from '../net/protocol'
import { draft } from '../store'
import { Prompt, Sent, useInterval, useTouchSurface } from '../ui'

const COLORS: [string, Message][] = [
  ['#1d2433', 'black'],
  ['#e8553f', 'red'],
  ['#3f8de8', 'blue'],
  ['#46b37a', 'green'],
  ['#f2b632', 'yellow'],
  ['#8a6a4f', 'brown'],
]
const WIDTHS: [number, Message][] = [[10, 'thin'], [30, 'thick']]

type Props = { view: DrawView; draftKey: string; onSend: (v: { strokes: Stroke[] }) => void }
type Saved = { strokes: Stroke[]; endsAt: number }

export function Draw({ view, draftKey, onSend }: Props) {
  const { t } = useCopy()
  const [saved] = useState(() => draft.get<Saved>(draftKey))
  const canvas = useTouchSurface<HTMLCanvasElement>()
  const paper = useRef<HTMLCanvasElement>(null)
  const cached = useRef<Stroke[] | null>(null)
  const [strokes, setStrokes] = useState<Stroke[]>(saved?.strokes ?? [])
  // Undo also brings a cleared picture back.
  const [past, setPast] = useState<Stroke[][]>(() => {
    const history = saved?.strokes ?? []
    const first = Math.max(0, history.length - 64)
    return history.slice(first).map((_, i) => history.slice(0, first + i))
  })
  const [color, setColor] = useState(COLORS[0][0])
  const [width, setWidth] = useState(WIDTHS[0][0])
  const [sent, setSent] = useState(false)
  const endsAt = useRef(view.seconds ? (saved?.endsAt ?? Date.now() + view.seconds * 1000) : 0).current
  const [left, setLeft] = useState(view.seconds ?? 0)
  const live = useRef<{ id: number; stroke: Stroke } | null>(null)
  const frame = useRef(0)

  const redraw = () => {
    const el = canvas.current
    const base = paper.current
    if (!el || !base) return
    const size = Math.round(el.clientWidth * Math.min(devicePixelRatio || 1, 3))
    if (!size) return
    // Finished strokes stay on their own layer during the next stroke.
    if (base.width !== size || base.height !== size || cached.current !== strokes) {
      base.width = base.height = size
      const background = base.getContext('2d')!
      for (const s of strokes) paint(background, s, size)
      cached.current = strokes
    }
    if (el.width !== size || el.height !== size) el.width = el.height = size
    const ctx = el.getContext('2d')!
    ctx.clearRect(0, 0, size, size)
    if (live.current) paint(ctx, live.current.stroke, size)
  }
  const redrawRef = useRef(redraw)
  redrawRef.current = redraw
  const schedule = () => {
    if (frame.current) return
    frame.current = requestAnimationFrame(() => {
      frame.current = 0
      redrawRef.current()
    })
  }
  useEffect(() => {
    schedule()
    draft.set(draftKey, { strokes: encode(strokes).strokes, endsAt } satisfies Saved)
  }, [strokes])
  useEffect(() => {
    if (!canvas.current) return
    const seen = new ResizeObserver(schedule)
    seen.observe(canvas.current)
    return () => {
      seen.disconnect()
      cancelAnimationFrame(frame.current)
      frame.current = 0
    }
  }, [])

  const commit = (next: Stroke[]) => {
    setPast((p) => [...p.slice(-63), strokes])
    setStrokes(next)
  }
  const add = (e: PointerEvent<HTMLCanvasElement>) => {
    const l = live.current
    if (!l || e.pointerId !== l.id) return
    const box = e.currentTarget.getBoundingClientRect()
    const events = e.nativeEvent.getCoalescedEvents?.() ?? []
    const { p } = l.stroke
    for (const c of events.length ? events : [e.nativeEvent]) {
      const x = Math.min(1000, Math.max(0, ((c.clientX - box.left) / box.width) * 1000))
      const y = Math.min(1000, Math.max(0, ((c.clientY - box.top) / box.height) * 1000))
      const n = p.length
      if (n && Math.hypot(x - p[n - 2], y - p[n - 1]) < 2) continue
      p.push(Math.round(x * 10) / 10, Math.round(y * 10) / 10)
    }
    schedule()
  }
  const down = (e: PointerEvent<HTMLCanvasElement>) => {
    if (live.current || e.button > 0) return // a second finger or a resting palm
    try {
      e.currentTarget.setPointerCapture(e.pointerId)
    } catch {
      /* the pointer is already gone */
    }
    live.current = { id: e.pointerId, stroke: { c: color, w: width, p: [] } }
    add(e)
  }
  const up = (e: PointerEvent<HTMLCanvasElement>) => {
    const l = live.current
    if (!l || e.pointerId !== l.id) return
    live.current = null
    commit([...strokes, l.stroke])
  }

  const send = () => {
    if (sent) return
    const all = live.current ? [...strokes, live.current.stroke] : strokes
    live.current = null
    setSent(true)
    onSend(encode(all))
  }
  useInterval(() => {
    if (!endsAt || sent) return
    const s = Math.max(0, Math.ceil((endsAt - Date.now()) / 1000))
    setLeft(s)
    if (s === 0) send()
  }, 250)

  if (sent) return <Sent emoji="🖼️" text={t('nice')} />
  return (
    <div className="fill draw">
      <div className="draw-head">
        <Prompt>{view.prompt}</Prompt>
        {!!endsAt && (
          <span className="clock" data-low={left <= 10 || undefined} role="timer">
            {Math.floor(left / 60)}:{String(left % 60).padStart(2, '0')}
          </span>
        )}
      </div>
      <div className="paper">
        <canvas ref={paper} aria-hidden="true" />
        <canvas ref={canvas} onPointerDown={down} onPointerMove={add} onPointerUp={up} onPointerCancel={up} aria-label={t('canvas')} />
      </div>
      <div className="tools">
        <div className="colors" role="radiogroup" aria-label={t('color')}>
          {COLORS.map(([c, name]) => (
            <button key={c} role="radio" aria-checked={c === color} aria-label={t(name)} onClick={() => setColor(c)}>
              <i style={{ background: c }} />
            </button>
          ))}
        </div>
        <div className="tool-row">
          <div className="widths" role="radiogroup" aria-label={t('pen')}>
            {WIDTHS.map(([w, name]) => (
              <button key={w} role="radio" aria-checked={w === width} aria-label={t(name)} onClick={() => setWidth(w)}>
                <i style={{ width: 6 + w * 0.6, height: 6 + w * 0.6, background: color }} />
              </button>
            ))}
          </div>
          <button
            className="tool"
            disabled={!past.length}
            onClick={() => {
              setStrokes(past[past.length - 1])
              setPast(past.slice(0, -1))
            }}
          >
            {t('undo')}
          </button>
          <button className="tool" disabled={!strokes.length} onClick={() => commit([])}>{t('clear')}</button>
        </div>
      </div>
      <button className="btn" disabled={!strokes.length} onClick={send}>{t('done')}</button>
    </div>
  )
}
