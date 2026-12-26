import { useCopy } from '../Language'
import { type CSSProperties, type PointerEvent, useEffect, useRef, useState } from 'react'
import { playSound, vibrate } from '../fx'
import {
  charge, clamp, CupMeter, flickStrength, RubMeter, RunMeter, slideCurl, SwingDetector, TiltSteering, trayTilt, YankDetector, type Swing,
} from '../motion/gestures'
import { SkateSignal } from '../motion/skate'
import { askForMotion, onSample, pageAngle, preferTouch, useMotionStatus, usePrefersTouch } from '../motion/sensors'
import type { MotionView, Rink } from '../net/protocol'
import { connection } from '../store'
import { Prompt, Sent, useInterval, useTouchSurface } from '../ui'

type Props = { view: MotionView; onSend: (value: unknown) => void }

/** Picks sensor or finger control; the player can always switch. */
export function Motion({ view, onSend }: Props) {
  const { t } = useCopy()
  const status = useMotionStatus()
  const byTouch = usePrefersTouch()
  // Switching the control starts the gesture over, so it ends with the answer.
  const [answered, setAnswered] = useState(false)
  const control = useRef(false)
  const answer = (value: unknown) => {
    setAnswered(true)
    onSend(value)
  }
  if (view.mode === 'stick') return <Stick view={view} />
  if (view.mode === 'sweep') return <Sweep view={view} onSend={onSend} />

  if (status === 'ask' && !byTouch && !answered)
    return (
      <div className="center pop">
        <Prompt>{view.prompt}</Prompt>
        <p className="sub">{t('motionNeeded')}</p>
        <div className="actions">
          <button className="btn" onClick={askForMotion}>{t('enableMotion')}</button>
          <button className="btn quiet" onClick={() => preferTouch(true)}>{t('useTouch')}</button>
        </div>
      </div>
    )

  if (!answered) control.current = !byTouch && (status === 'active' || status === 'waiting')
  const Mode = { swing: Swinging, tilt: Tilt, yank: Yank, steady: Steady, cup: Cup, run: Run, balance: view.skate ? Skating : Balance }[view.mode]
  if (!Mode) return <div className="center"><Prompt>{view.prompt}</Prompt></div>
  return (
    <>
      <Mode key={String(control.current)} view={view} onSend={answer} sensors={control.current} />
      {status !== 'unsupported' && status !== 'denied' && view.mode !== 'tilt' && !answered && (
        <button className="link switch" onClick={() => preferTouch(!byTouch)}>
          {byTouch ? t('useMotion') : t('useTouch')}
        </button>
      )}
    </>
  )
}

type ModeProps = Props & { sensors: boolean }
const Hint = ({ view, own }: { view: MotionView; own: string }) => <p className="sub">{view.hint ?? own}</p>

// ---------------------------------------------------------------- swing

/**
 * The screen only sets the starting line. Power and curl are in the hand: how
 * hard the swing is and how far the wrist turns. The curl is never previewed.
 */
function Swinging({ view, onSend, sensors }: ModeProps) {
  const { t } = useCopy()
  const [thrown, setThrown] = useState(false)
  const [aim, setAim] = useState(0)
  const rink = view.rink
  const latest = useRef({ aim })
  latest.current = { aim }
  // Repeated because single samples may get lost on the way.
  useInterval(() => {
    if (rink && !thrown) connection.motion(latest.current)
  }, 60)
  const send = (s: Swing) => {
    vibrate(60)
    playSound('whoosh')
    setThrown(true)
    onSend(rink ? { ...s, angle: aim } : s)
  }
  if (thrown) return <Sent emoji="💨" text={t('thrown')} />
  const Throw = sensors ? HoldAndSwing : HoldToCharge
  if (!rink) return <div className="fill"><Prompt>{view.prompt}</Prompt><Throw view={view} onThrow={send} /></div>
  return (
    <div className="fill throw">
      {view.coach && <p className="step"><b>1</b>{t('aim')}</p>}
      <AimPad rink={rink} aim={aim} onAim={setAim} />
      {view.coach ? (
        <p className="step"><b>2</b>{sensors ? t('swingForward') : t('holdRelease')}</p>
      ) : (
        <p className="sub">{sensors ? t('curveWrist') : t('curveTouch')}</p>
      )}
      <Throw view={view} onThrow={send} />
    </div>
  )
}

type ThrowProps = { view: MotionView; onThrow: (s: Swing) => void }

/** The sheet from above. Dragging anywhere moves the line, finely and without jumps. */
function AimPad({ rink, aim, onAim }: { rink: Rink; aim: number; onAim: (v: number) => void }) {
  const { t } = useCopy()
  const area = useTouchSurface<HTMLDivElement>()
  const canvas = useRef<HTMLCanvasElement>(null)
  const drag = useRef<{ id: number; x: number; aim: number } | null>(null)
  const [box, setBox] = useState({ w: 0, h: 0 })
  useEffect(() => {
    const el = area.current!
    const o = new ResizeObserver(() => setBox({ w: el.clientWidth, h: el.clientHeight }))
    o.observe(el)
    return () => o.disconnect()
  }, [])
  /** px per metre */
  const unit = Math.min(box.w / (rink.half * 2 + 0.3), box.h / (rink.cans ? 2.9 : 7.2))

  useEffect(() => {
    const c = canvas.current!
    if (!box.w) return
    const dpr = Math.min(3, window.devicePixelRatio || 1)
    c.width = box.w * dpr
    c.height = box.h * dpr
    const g = c.getContext('2d')!
    g.scale(dpr, dpr)
    const css = getComputedStyle(c)
    const accent = css.getPropertyValue('--accent').trim() || '#f0663f'
    const X = (x: number) => box.w / 2 + x * unit
    // Only the last stretch, slightly tilted. No other distortion, so a straight shot looks straight.
    const tilt = 0.62
    const Y = (z: number) => (2.35 + z) * unit * tilt
    const disc = (x: number, z: number, r: number) => {
      g.beginPath()
      g.ellipse(X(x), Y(z), r * unit, r * unit * tilt, 0, 0, Math.PI * 2)
      g.fill()
    }
    if (rink.cans) {
      stall(g, box, unit, rink.cans, clamp(aim * rink.aim, 0.2 - rink.half, rink.half - 0.2), accent)
      return
    }
    g.fillStyle = '#dcebf1'
    g.beginPath()
    g.roundRect(X(-rink.half), 0, rink.half * 2 * unit, box.h, 18)
    g.fill()
    g.save()
    g.clip()
    for (const [r, col] of [[1.8, '#3f7fc4'], [1.2, '#f7f3ea'], [0.6, '#d8433a'], [0.2, '#f6bd4b']] as const) {
      g.fillStyle = col
      disc(0, 0, r)
    }
    for (const [x, z, col] of rink.stones) {
      g.fillStyle = col
      g.strokeStyle = '#1d2433'
      g.lineWidth = 2
      disc(x, z, 0.2)
      g.stroke()
    }
    const end = clamp(aim * rink.aim, 0.2 - rink.half, rink.half - 0.2)
    const line = () => {
      g.beginPath()
      g.moveTo(X(end), Y(0))
      g.lineTo(X(0), Y(rink.start))
      g.stroke()
    }
    g.lineCap = g.lineJoin = 'round'
    g.strokeStyle = '#1d2433'
    g.lineWidth = 9
    line()
    g.strokeStyle = accent
    g.lineWidth = 5
    line()
    g.fillStyle = accent
    g.lineWidth = 3
    g.strokeStyle = '#1d2433'
    disc(end, 0, 0.24)
    g.stroke()
    g.restore()
  }, [box, unit, aim, rink])

  const step = (v: number) => onAim(Math.round(clamp(v, -1, 1) * 100) / 100)
  return (
    <div
      ref={area}
      className="aimpad"
      role="slider"
      tabIndex={0}
      aria-label={t('direction')}
      aria-valuemin={-100}
      aria-valuemax={100}
      aria-valuenow={Math.round(aim * 100)}
      onKeyDown={(e) => {
        if (e.key === 'ArrowLeft') step(aim - 0.05)
        if (e.key === 'ArrowRight') step(aim + 0.05)
      }}
      onPointerDown={(e) => {
        if (drag.current) return
        e.currentTarget.setPointerCapture?.(e.pointerId)
        drag.current = { id: e.pointerId, x: e.clientX, aim }
      }}
      onPointerMove={(e) => {
        const d = drag.current
        if (d?.id === e.pointerId) step(d.aim + (e.clientX - d.x) / (unit * rink.aim * 1.1))
      }}
      onPointerUp={() => (drag.current = null)}
      onPointerCancel={() => (drag.current = null)}
    >
      <canvas ref={canvas} style={{ width: box.w, height: box.h }} />
      <span className="aimtip" data-gone={aim !== 0 || undefined}>← {t('dragAim')} →</span>
    </div>
  )
}

/** The market stall from the front: tins on the counter and where the snowball will fly. */
function stall(g: CanvasRenderingContext2D, box: { w: number; h: number }, unit: number, cans: [number, number, string][], x: number, accent: string) {
  const X = (m: number) => box.w / 2 + m * unit
  const floor = box.h - 0.42 * unit
  g.beginPath()
  g.roundRect(0, 0, box.w, box.h, 18)
  g.fillStyle = '#2a1a16'
  g.fill()
  g.save()
  g.clip()
  g.fillStyle = '#a9713f'
  g.fillRect(0, floor, box.w, box.h)
  g.fillStyle = '#c58a52'
  g.fillRect(0, floor, box.w, 0.09 * unit)
  const n = Math.max(6, Math.round(box.w / 44))
  for (let i = 0; i < n; i++) {
    g.fillStyle = i % 2 ? '#f7f3ea' : '#c4332c'
    g.beginPath()
    g.roundRect((i * box.w) / n, -20, box.w / n, 46, [0, 0, 16, 16])
    g.fill()
  }
  const w = 0.3 * unit
  const h = 0.36 * unit
  for (const [cx, cy, col] of cans) {
    const left = X(cx) - w / 2
    const top = floor - cy * unit - h
    g.fillStyle = '#dfe6ee'
    g.beginPath()
    g.roundRect(left, top, w, h, 5)
    g.fill()
    g.fillStyle = col
    g.fillRect(left, top + h * 0.14, w, h * 0.72)
  }
  const mid = floor - 0.75 * unit
  for (const [col, wide] of [['#1d2433', 9], [accent, 5]] as const) {
    g.strokeStyle = col
    g.lineWidth = wide
    g.lineCap = 'round'
    g.beginPath()
    g.moveTo(X(x), box.h - 8)
    g.lineTo(X(x), mid + 0.24 * unit)
    g.moveTo(X(x) + 0.24 * unit, mid)
    g.arc(X(x), mid, 0.24 * unit, 0, Math.PI * 2)
    g.stroke()
  }
  g.restore()
}

function HoldAndSwing({ onThrow }: ThrowProps) {
  const { t } = useCopy()
  const [armed, setArmed] = useState(false)
  const [missed, setMissed] = useState(false)
  const detector = useRef<SwingDetector | null>(null)
  const pointer = useRef(-1)
  const button = useTouchSurface<HTMLButtonElement>()
  const thrown = useRef(false)

  const finish = (s: Swing | null) => {
    detector.current = null
    pointer.current = -1
    if (thrown.current) return
    setArmed(false)
    if (s) {
      thrown.current = true
      onThrow(s)
    } else setMissed(true)
  }
  useEffect(
    () =>
      onSample((s) => {
        const d = detector.current
        if (!d) return
        const r = d.feed(s)
        button.current?.style.setProperty('--live', String(d.live))
        if (r) finish(r)
      }),
    [],
  )
  const down = (e: PointerEvent<HTMLButtonElement>) => {
    if (detector.current) return
    try {
      e.currentTarget.setPointerCapture(e.pointerId)
    } catch {
      /* keep going without capture */
    }
    pointer.current = e.pointerId
    detector.current = new SwingDetector()
    vibrate(20)
    setArmed(true)
    setMissed(false)
  }
  const up = (e: PointerEvent) => {
    if (e.pointerId === pointer.current && detector.current) finish(detector.current.release())
  }
  return (
    <div className="throwbox">
      <button ref={button} className="btn hold" data-armed={armed || undefined} onPointerDown={down} onPointerUp={up} onPointerCancel={up}>
        {armed ? t('swing') : missed ? t('missed') : t('holdSwing')}
      </button>
    </div>
  )
}

/** Without sensors: hold, watch the bar, let go. Sliding sideways meanwhile gives curl. */
function HoldToCharge({ view, onThrow }: ThrowProps) {
  const { t } = useCopy()
  const [since, setSince] = useState(0)
  const gauge = useRef<HTMLElement>(null)
  const pointer = useRef<number | null>(null)
  const from = useRef(0)
  const button = useTouchSurface<HTMLButtonElement>()
  const ideal = view.rink?.ideal ?? 0.6
  const cancel = () => {
    pointer.current = null
    setSince(0)
    if (gauge.current) gauge.current.style.transform = 'scaleX(0)'
  }
  useEffect(() => {
    if (!since) return
    let inZone = false
    let frame = requestAnimationFrame(function step(now) {
      const value = charge(Math.max(0, now - since))
      if (gauge.current) gauge.current.style.transform = `scaleX(${value})`
      const near = Math.abs(value - ideal) <= 0.1
      if (near && !inZone) vibrate(15)
      inZone = near
      frame = requestAnimationFrame(step)
    })
    document.addEventListener('visibilitychange', cancel)
    return () => {
      cancelAnimationFrame(frame)
      document.removeEventListener('visibilitychange', cancel)
    }
  }, [since, ideal])
  return (
    <div className="throwbox">
      <div className="charge" aria-hidden="true">
        <u style={{ left: `${(ideal - 0.1) * 100}%`, width: '20%' }} />
        <i ref={gauge} style={{ transform: 'scaleX(0)' }} />
      </div>
      <button
        ref={button}
        className="btn hold"
        data-armed={!!since || undefined}
        onPointerDown={(e) => {
          if (pointer.current != null) return
          pointer.current = e.pointerId
          e.currentTarget.setPointerCapture?.(e.pointerId)
          from.current = e.clientX
          setSince(performance.now())
        }}
        onPointerUp={(e) => {
          if (!since || pointer.current !== e.pointerId) return
          const p = charge(performance.now() - since)
          cancel()
          if (p >= 0.08) onThrow({ power: p, angle: 0, spin: slideCurl(e.clientX - from.current) })
        }}
        onPointerCancel={(e) => { if (pointer.current === e.pointerId) cancel() }}
      >
        {since ? t('release') : t('power')}
      </button>
    </div>
  )
}

// ---------------------------------------------------------------- sweep

function Sweep({ view, onSend }: Props) {
  const { t } = useCopy()
  const area = useTouchSurface<HTMLDivElement>()
  const broom = useRef<HTMLSpanElement>(null)
  const meter = useRef(new RubMeter()).current
  const fingers = useRef(new Map<number, { x: number; y: number }>()).current
  const [done, setDone] = useState(false)
  const last = useRef(performance.now())
  useInterval(() => {
    if (done) return
    const now = performance.now()
    const v = meter.tick(now - last.current)
    last.current = now
    area.current?.style.setProperty('--live', String(v))
    connection.motion({ sweep: v })
  }, 50)
  const move = (e: PointerEvent<HTMLDivElement>) => {
    const old = fingers.get(e.pointerId)
    if (!old) return
    const box = e.currentTarget.getBoundingClientRect()
    meter.move(Math.hypot(e.clientX - old.x, e.clientY - old.y), Math.min(box.width, 500))
    fingers.set(e.pointerId, { x: e.clientX, y: e.clientY })
    if (broom.current) broom.current.style.transform = `translate(${e.clientX - box.left - box.width / 2}px, ${e.clientY - box.top - box.height / 2}px)`
  }
  const up = (e: PointerEvent) => void fingers.delete(e.pointerId)
  if (done) return <Sent text={t('stopped')} />
  return (
    <div className="fill">
      <Prompt>{view.prompt}</Prompt>
      <div
        ref={area}
        className="ice"
        onPointerDown={(e) => {
          e.currentTarget.setPointerCapture?.(e.pointerId)
          fingers.set(e.pointerId, { x: e.clientX, y: e.clientY })
        }}
        onPointerMove={move}
        onPointerUp={up}
        onPointerCancel={up}
      >
        <p>{view.hint ?? t('rub')}</p>
        <span ref={broom} className="broom" aria-hidden="true">{view.tool === 'reel' ? '🎣' : '🧹'}</span>
        <i className="meter" />
      </div>
      {view.tool !== 'reel' && (
        <button
          className="btn"
          onClick={() => {
            setDone(true)
            onSend('stop')
          }}
        >
          {t('stop')}
        </button>
      )}
    </div>
  )
}

// ---------------------------------------------------------------- tilt

/** The one action button; it fills up again before the next tap counts. */
function Boost({ view }: { view: MotionView }) {
  const { t } = useCopy()
  const [resting, setResting] = useState(false)
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined)
  useEffect(() => () => clearTimeout(timer.current), [])
  const push = () => {
    if (resting) return
    vibrate(30)
    connection.tap(view.v, 'boost')
    if (!view.button?.wait) return
    setResting(true)
    timer.current = setTimeout(() => setResting(false), view.button.wait * 1000)
  }
  return (
    <button className="boost" data-resting={resting || undefined} style={{ '--wait': `${view.button?.wait ?? 0}s` } as CSSProperties} onPointerDown={push} onClick={(e) => e.detail === 0 && push()}>
      <span aria-hidden="true">{view.button?.emoji ?? '🚀'}</span> {view.button?.label ?? t('boost')}
    </button>
  )
}

// ---------------------------------------------------------------- stick

const REACH = 58

/** A thumb stick that starts wherever the thumb lands, and one big button. */
function Stick({ view }: { view: MotionView }) {
  const { t } = useCopy()
  const area = useTouchSurface<HTMLDivElement>()
  const now = useRef({ x: 0, y: 0 })
  const from = useRef<{ id: number; x: number; y: number } | null>(null)
  const base = useRef<HTMLDivElement>(null)
  const knob = useRef<HTMLElement>(null)
  const [held, setHeld] = useState(false)
  useInterval(() => connection.motion(now.current), 33)

  const draw = (dx: number, dy: number) => {
    const far = Math.hypot(dx, dy)
    const k = far > REACH ? REACH / far : 1
    now.current = { x: Math.round((dx * k * 1000) / REACH) / 1000, y: Math.round((dy * k * 1000) / REACH) / 1000 }
    if (knob.current) knob.current.style.transform = `translate(${dx * k}px, ${dy * k}px)`
  }
  const end = (e: PointerEvent) => {
    if (from.current?.id !== e.pointerId) return
    from.current = null
    setHeld(false)
    draw(0, 0)
    if (base.current) base.current.style.transform = ''
  }
  return (
    <div className="fill">
      <Prompt>{view.prompt}</Prompt>
      {view.hint && <p className="sub">{view.hint}</p>}
      <div className="stick-stage" data-alone={!view.button || undefined}>
        <div
          ref={area}
          className="pad thumbstick"
          data-held={held || undefined}
          onPointerDown={(e) => {
            if (from.current) return
            e.currentTarget.setPointerCapture?.(e.pointerId)
            from.current = { id: e.pointerId, x: e.clientX, y: e.clientY }
            const box = e.currentTarget.getBoundingClientRect()
            if (base.current)
              base.current.style.transform = `translate(${e.clientX - box.left - box.width / 2}px, ${e.clientY - box.top - box.height / 2}px)`
            setHeld(true)
          }}
          onPointerMove={(e) => {
            const f = from.current
            if (f?.id === e.pointerId) draw(e.clientX - f.x, e.clientY - f.y)
          }}
          onPointerUp={end}
          onPointerCancel={end}
          onLostPointerCapture={end}
        >
          <p>{t('drag')}</p>
          <div ref={base} className="stick-base">
            <i ref={knob} className="knob" />
          </div>
        </div>
        {view.button && <Boost view={view} />}
      </div>
    </div>
  )
}

// ---------------------------------------------------------------- run

/** One surface for both games. Rubbing in any direction builds speed, while
 * steering is relative to the first touch. Lifting the finger centres the skate. */
function useShakeAndLean(sensors: boolean, view: MotionView, skate?: (now: number, at: number, x: number) => void) {
  const balance = view.mode === 'balance'
  const area = useTouchSurface<HTMLDivElement>()
  const energy = useRef(0)
  const lean = useRef(0)
  const rub = useRef(new RubMeter(170)).current
  const at = useRef<{ id: number; start: number; x: number; y: number; width: number } | null>(null)
  const last = useRef(performance.now())
  const lastSample = useRef(-Infinity)
  useEffect(() => {
    // A locked phone can lose pointerup while JS timers keep running.
    const reset = () => {
      at.current = null
      lean.current = 0
      lastSample.current = -Infinity
    }
    document.addEventListener('visibilitychange', reset)
    return () => document.removeEventListener('visibilitychange', reset)
  }, [])
  useEffect(() => {
    if (!sensors) return
    const meter = new RunMeter()
    return onSample((s) => {
      lastSample.current = s.t
      energy.current = meter.feed(s)
      if (view.skate) lean.current = trayTilt(s, pageAngle()).x
      else if (balance) lean.current += (trayTilt(s, pageAngle()).x - lean.current) * 0.35
    })
  }, [sensors, balance, view.skate])
  useInterval(() => {
    const now = performance.now()
    if (skate) {
      if (!document.hidden) skate(now, lastSample.current, Math.round(lean.current * 1000) / 1000)
      return
    }
    if (!sensors) energy.current = rub.tick(now - last.current)
    else if (now - lastSample.current > 300) {
      // The OS can pause sensors even while the network is still running.
      energy.current = 0
      lean.current = 0
    }
    last.current = now
    const x = Math.round(lean.current * 1000) / 1000
    const e = Math.round(energy.current * 1000) / 1000
    area.current?.style.setProperty('--live', String(Math.min(1, e * 1.4)))
    if (balance) area.current?.style.setProperty('--x', String(x))
    connection.motion({ v: view.v, ...(balance ? { x } : {}), e, touch: sensors ? 0 : 1 })
  }, balance ? 33 : 50)
  const lift = (e: PointerEvent) => {
    if (at.current?.id !== e.pointerId) return
    at.current = null
    lean.current = 0
  }
  return {
    ref: area,
    onPointerDown(e: PointerEvent<HTMLDivElement>) {
      if (sensors || at.current) return
      e.currentTarget.setPointerCapture?.(e.pointerId)
      at.current = {
        id: e.pointerId, start: e.clientX, x: e.clientX, y: e.clientY,
        width: Math.min(e.currentTarget.clientWidth, 400),
      }
    },
    onPointerMove(e: PointerEvent<HTMLDivElement>) {
      const f = at.current
      if (f?.id !== e.pointerId) return
      rub.move(Math.hypot(e.clientX - f.x, e.clientY - f.y), f.width)
      f.x = e.clientX
      f.y = e.clientY
      if (balance) lean.current = clamp((f.x - f.start) / Math.min(90, f.width / 3), -1, 1)
    },
    onPointerUp: lift,
    onPointerCancel: lift,
    onLostPointerCapture: lift,
  }
}

function Run({ view, sensors }: ModeProps) {
  const { t } = useCopy()
  const controls = useShakeAndLean(sensors, view)
  return (
    <div className="fill">
      <Prompt>{view.prompt}</Prompt>
      <p className="sub">{sensors ? view.hint ?? t('shake') : view.touchHint ?? t('rubStop')}</p>
      <div {...controls} className="pad run">
        <i className="run-ring" />
        <span className="run-pic" aria-hidden="true">{view.button?.emoji ?? '👣'}</span>
      </div>
    </div>
  )
}

function Balance({ view, sensors }: ModeProps) {
  const { t } = useCopy()
  const controls = useShakeAndLean(sensors, view)
  return (
    <div className="fill">
      <Prompt>{view.prompt}</Prompt>
      <p className="sub">{sensors ? view.hint ?? t('lean') : view.touchHint ?? t('rubSpeed')}</p>
      <div {...controls} className="pad balance-stage" aria-hidden="true">
        <div className="balance">
          <span>{view.button?.emoji ?? '⛸️'}</span>
        </div>
      </div>
    </div>
  )
}

function Skating({ view, sensors }: ModeProps) {
  const { t } = useCopy()
  const [signal] = useState(() => new SkateSignal(view.v, !sensors, performance.now()))
  const [status, setStatus] = useState(() => signal.status(performance.now(), !sensors))
  const practice = view.skate === 'practice'
  useEffect(() => connection.onFx((fx) => {
    if (fx.kind === 'skate') signal.confirm(fx, performance.now())
  }), [signal])
  const controls = useShakeAndLean(sensors, view, (now, at, x) => {
    const packet = signal.packet(now, at, x)
    if (packet) {
      controls.ref.current?.style.setProperty('--local', String(signal.local(x)))
      connection.motion(packet)
    }
    const next = signal.status(now, !!packet)
    controls.ref.current?.style.setProperty('--received', String(next.x ?? 0))
    if (practice && ((next.left && !status.left) || (next.right && !status.right))) {
      vibrate(35)
      playSound('tick')
    }
    if (next.tv !== status.tv || next.sensor !== status.sensor ||
        next.cue !== status.cue || next.left !== status.left || next.right !== status.right) setStatus(next)
  })
  const label = (state: typeof status.tv) => state === 'missing' ? t('skateMissing') : t('skateWaiting')
  const direction = status.cue < 0 ? '← ' + t('skateLeft') : status.cue > 0 ? t('skateRight') + ' →' : t('skateFlat')
  return (
    <div className="fill skating">
      <Prompt>{view.prompt}</Prompt>
      <p className="sub">{sensors ? view.hint : view.touchHint}</p>
      <div {...controls} className="pad skate-pad" data-touch={!sensors || undefined}>
        <div className="skate-cues">
          {practice ? <>
            <span data-done={status.left}>← {t('skateLeft')} {status.left && '✓'}</span>
            <span data-done={status.right}>{status.right && '✓'} {t('skateRight')} →</span>
          </> : <strong>{status.tv === 'live' && direction}</strong>}
        </div>
        <div className="skate-signal" data-signal={status.sensor}>
          <div role="status">
            <b>{sensors ? t('skatePhone') : t('skateFinger')}</b>
            {status.sensor !== 'live' && <span>{label(status.sensor)}</span>}
          </div>
          <div className="skate-track">{status.sensor === 'live' && <i />}</div>
        </div>
        <div className="skate-signal" data-signal={status.tv}>
          <div role="status">
            {status.tv === 'live' ? <b>✓ {t('skateReceived')}</b> : <><b>TV</b><span>{label(status.tv)}</span></>}
          </div>
          <div className="skate-track" style={{ '--local': 'var(--received, 0)' } as CSSProperties}>
            {status.tv === 'live' && <i />}
          </div>
        </div>
      </div>
    </div>
  )
}

function Tilt({ view, sensors }: ModeProps) {
  const { t } = useCopy()
  const now = useRef({ x: 0, y: 0 })
  const root = useRef<HTMLDivElement>(null)
  const status = useMotionStatus()
  const [quarter, setQuarter] = useState(0)
  const [ready, setReady] = useState(!sensors)

  useEffect(() => {
    if (!sensors) return
    const steering = new TiltSteering()
    return onSample((s) => {
      const angle = pageAngle()
      now.current = steering.feed(s, angle)
      if (!steering.top) return
      setReady(true)
      // Turn the picture so it stands upright for the player even with rotation lock on.
      setQuarter((((steering.top === 1 ? 90 : 270) - angle) % 360 + 360) % 360)
      root.current?.style.setProperty('--x', String(now.current.x))
    })
  }, [sensors])
  useInterval(() => connection.motion(now.current), 33)

  const boost = <Boost view={view} />
  const swap = status !== 'unsupported' && status !== 'denied' && (
    <button className="link switch" onClick={() => preferTouch(sensors)}>
      {sensors ? t('useTouch') : t('useMotion')}
    </button>
  )

  if (!sensors)
    return (
      <div className="fill">
        <Prompt>{view.prompt}</Prompt>
        <Pad label={t('steer')} onMove={(p) => (now.current = p)} />
        {boost}
        {swap}
      </div>
    )
  if (!ready)
    return (
      <div className="center">
        <div className="turn-phone" aria-hidden="true"><i /></div>
        <Prompt>{view.prompt}</Prompt>
        <Hint view={view} own={t('wheel')} />
        {swap}
      </div>
    )
  return (
    <div ref={root} className="wheel-stage" data-quarter={quarter}>
      <div className="wheel-inner">
        <div className="wheel-side">
          <Wheel />
        </div>
        <div className="wheel-side">
          <Prompt>{view.prompt}</Prompt>
          {boost}
          {swap}
        </div>
      </div>
    </div>
  )
}

const Wheel = () => (
  <svg className="wheel" viewBox="0 0 200 200" aria-hidden="true">
    <circle cx="100" cy="100" r="82" fill="none" stroke="#f7f3ea" strokeWidth="22" />
    <path d="M100 18a82 82 0 0 1 22 3" fill="none" stroke="var(--accent)" strokeWidth="22" transform="rotate(-8 100 100)" />
    <path d="M26 104h148M100 104v70" stroke="#f7f3ea" strokeWidth="16" />
    <circle cx="100" cy="104" r="26" fill="var(--accent)" />
  </svg>
)

/** Thumb stick that springs back. x right, y down, both -1..1. */
function Pad({ label, onMove }: { label: string; onMove: (p: { x: number; y: number }) => void }) {
  const area = useTouchSurface<HTMLDivElement>()
  const from = useRef<{ id: number; x: number; y: number } | null>(null)
  const knob = useRef<HTMLElement>(null)
  const set = (x: number, y: number) => {
    onMove({ x: Math.round(x * 1000) / 1000, y: Math.round(y * 1000) / 1000 })
    if (knob.current) knob.current.style.transform = `translate(${x * 90}px, ${y * 90}px)`
  }
  const end = (e: PointerEvent) => {
    if (from.current?.id !== e.pointerId) return
    from.current = null
    set(0, 0)
  }
  return (
    <div
      ref={area}
      className="pad"
      onPointerDown={(e) => {
        if (from.current) return
        e.currentTarget.setPointerCapture?.(e.pointerId)
        from.current = { id: e.pointerId, x: e.clientX, y: e.clientY }
      }}
      onPointerMove={(e) => {
        const f = from.current
        if (f?.id === e.pointerId) set(clamp((e.clientX - f.x) / 90, -1, 1), clamp((e.clientY - f.y) / 90, -1, 1))
      }}
      onPointerUp={end}
      onPointerCancel={end}
    >
      <p>{label}</p>
      <i ref={knob} className="knob" />
    </div>
  )
}

// ---------------------------------------------------------------- yank

function Yank({ view, onSend, sensors }: ModeProps) {
  const { t } = useCopy()
  const [done, setDone] = useState(false)
  const still = useRef(sensors ? 1 : 0)
  const root = useRef<HTMLDivElement>(null)
  const surface = useTouchSurface<HTMLDivElement>()
  const sent = useRef(false)
  const pull = (strength: number) => {
    if (sent.current) return
    sent.current = true
    vibrate(80)
    playSound('whoosh')
    setDone(true)
    onSend({ strength })
  }
  useEffect(() => {
    if (!sensors) return
    const d = new YankDetector()
    return onSample((s) => {
      const r = d.feed(s)
      still.current = d.still
      if (r != null) pull(r)
    })
  }, [sensors])

  // Finger version: rest the finger, then flick it up.
  const trail = useRef<{ t: number; y: number; x: number }[]>([])
  const finger = useRef(-1)
  useInterval(() => {
    if (done) return
    if (!sensors) {
      const now = performance.now()
      const recent = trail.current.filter((p) => p.t > now - 400)
      const path = recent.reduce((n, p, i) => (i ? n + Math.hypot(p.x - recent[i - 1].x, p.y - recent[i - 1].y) : 0), 0)
      const want = finger.current < 0 ? 0 : clamp(1 - path / 60)
      still.current += (want - still.current) * 0.35
    }
    const v = Math.round(still.current * 100) / 100
    root.current?.style.setProperty('--still', String(v))
    connection.motion({ still: v })
  }, 100)

  if (done) return <Sent emoji="🎣" text={t('pulled')} />
  const calm = (
    <div className="calm" aria-hidden="true">
      <i />
      <b>🎣</b>
    </div>
  )
  return (
    <div className="fill" ref={root}>
      <Prompt>{view.prompt}</Prompt>
      {sensors ? (
        <>
          <Hint view={view} own={t('yank')} />
          <div className="grow">{calm}</div>
        </>
      ) : (
        <>
          <p className="sub">{t('swipe')}</p>
          <div
            ref={surface}
            className="pad"
            onPointerDown={(e) => {
              if (finger.current >= 0) return
              e.currentTarget.setPointerCapture?.(e.pointerId)
              finger.current = e.pointerId
              trail.current = [{ t: performance.now(), x: e.clientX, y: e.clientY }]
            }}
            onPointerMove={(e) => {
              if (e.pointerId !== finger.current) return
              trail.current.push({ t: performance.now(), x: e.clientX, y: e.clientY })
              if (trail.current.length > 200) trail.current.splice(0, 100)
            }}
            onPointerUp={(e) => {
              if (e.pointerId !== finger.current) return
              finger.current = -1
              const s = flickStrength(trail.current, e.currentTarget.clientHeight)
              if (s != null) pull(s)
            }}
            onPointerCancel={() => (finger.current = -1)}
          >
            {calm}
          </div>
        </>
      )}
    </div>
  )
}

// ---------------------------------------------------------------- steady

function Steady({ view, sensors }: ModeProps) {
  const { t } = useCopy()
  const now = useRef({ x: 0, y: 0 })
  const finger = useRef({ x: 0, y: 0 })
  const root = useRef<HTMLDivElement>(null)
  useEffect(() => (sensors ? onSample((s) => void (now.current = trayTilt(s, pageAngle()))) : undefined), [sensors])
  useInterval(() => {
    if (!sensors) {
      // A finger has no tremble of its own, so the tray sways and the finger evens it out.
      const t = performance.now() / 1000
      const sway = (a: number) => 0.3 * Math.sin(t * 0.9 + a) + 0.15 * Math.sin(t * 2.1 + a * 2)
      const mixed = (s: number, f: number) => Math.round(clamp(s + f, -1, 1) * 1000) / 1000
      now.current = { x: mixed(sway(0), finger.current.x), y: mixed(sway(2), finger.current.y) }
    }
    root.current?.style.setProperty('--x', String(now.current.x))
    root.current?.style.setProperty('--y', String(now.current.y))
    connection.motion(now.current)
  }, 33)
  const tray = <div className="tray" aria-hidden="true"><i /></div>
  return (
    <div className="fill" ref={root}>
      <Prompt>{view.prompt}</Prompt>
      {sensors ? (
        <>
          <Hint view={view} own={t('tray')} />
          <div className="grow">{tray}</div>
        </>
      ) : (
        <>
          <p className="sub">{t('ball')}</p>
          <div className="grow">{tray}</div>
          <Pad label={t('balance')} onMove={(p) => (finger.current = p)} />
        </>
      )}
    </div>
  )
}

// ---------------------------------------------------------------- cup

/** A full cup from above. The TV decides how much of a wave spills. */
function Cup({ view, sensors }: ModeProps) {
  const { t } = useCopy()
  const root = useRef<HTMLDivElement>(null)
  const finger = useRef({ x: 0, y: 0 })
  const last = useRef({ x: 0, y: 0 })
  const meter = useRef(new CupMeter()).current
  /** highest since the last message, so no splash gets lost between two */
  const peak = useRef({ wave: 0, moving: 0 })
  useEffect(
    () =>
      sensors
        ? onSample((s) => {
            meter.feed(s, pageAngle())
            peak.current.wave = Math.max(peak.current.wave, meter.wave)
            peak.current.moving = Math.max(peak.current.moving, meter.moving)
          })
        : undefined,
    [sensors],
  )
  useInterval(() => {
    let { x, y } = meter
    let { wave, moving } = peak.current
    if (!sensors) {
      const t = performance.now() / 1000
      const sway = (a: number) => 0.34 * Math.sin(t * 1.1 + a) + 0.2 * Math.sin(t * 2.6 + a * 2)
      x = clamp(sway(0) + finger.current.x, -1, 1)
      y = clamp(sway(2) + finger.current.y, -1, 1)
      wave = Math.hypot(x, y) / 0.75
      moving = Math.hypot(finger.current.x - last.current.x, finger.current.y - last.current.y) * 4
      last.current = { ...finger.current }
    }
    const el = root.current
    if (el) {
      el.style.setProperty('--x', String(clamp(x, -1, 1)))
      el.style.setProperty('--y', String(clamp(y, -1, 1)))
      el.dataset.wave = wave > 0.8 ? 'high' : wave > 0.34 ? 'mid' : 'low'
    }
    const n = (v: number) => Math.round(v * 1000) / 1000
    connection.motion({ j: n(wave), a: Math.round(moving * 1e4) / 1e4, x: n(clamp(x, -1, 1)), y: n(clamp(y, -1, 1)), touch: sensors ? 0 : 1 })
    peak.current = { wave: meter.wave, moving: meter.moving }
  }, 50)
  const cup = (
    <div className="cup" aria-hidden="true">
      <div className="choc">
        <i />
        <i />
        <i />
      </div>
    </div>
  )
  return (
    <div className="fill" ref={root} data-wave="low">
      <Prompt>{sensors ? view.prompt : t('chocolate')}</Prompt>
      {sensors ? <Hint view={view} own={t('cup')} /> : <p className="sub">{t('slosh')}</p>}
      <div className="grow">{cup}</div>
      {!sensors && <Pad label={t('balance')} onMove={(p) => (finger.current = p)} />}
    </div>
  )
}
