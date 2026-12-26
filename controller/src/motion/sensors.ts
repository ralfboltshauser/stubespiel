import { useSyncExternalStore } from 'react'
import { accelerationSign, Normalizer, type Sample, type Vec } from './gestures'

/** Browser side of the motion sensors: permission, sign differences, status. */

export type MotionStatus =
  | 'unsupported' // no sensor, or the browser withholds it
  | 'ask' // iOS: needs a tap first
  | 'denied'
  | 'waiting' // allowed, first reading not here yet
  | 'active'

type Asker = { requestPermission?: () => Promise<'granted' | 'denied'> }
const MotionEvent_ = (typeof DeviceMotionEvent === 'undefined' ? undefined : DeviceMotionEvent) as unknown as Asker | undefined
const OrientationEvent_ = (typeof DeviceOrientationEvent === 'undefined' ? undefined : DeviceOrientationEvent) as unknown as
  | Asker
  | undefined
const isIOS = /iPhone|iPad|iPod/.test(navigator.userAgent) || (/Mac/.test(navigator.userAgent) && navigator.maxTouchPoints > 1)

let status: MotionStatus = 'unsupported'
let byTouch = false
const listeners = new Set<() => void>()
const samples = new Set<(s: Sample) => void>()
const normalizer = new Normalizer()
let sign: 1 | -1 = isIOS ? -1 : 1
let signVotes = 0
let raw: Vec | null = null
let running = false

function setStatus(s: MotionStatus) {
  if (s === status) return
  status = s
  listeners.forEach((fn) => fn())
}

function onMotion(e: DeviceMotionEvent) {
  const g = e.accelerationIncludingGravity
  if (!g || g.x == null || g.y == null || g.z == null) return // desktop browsers send one empty event
  // Some browsers also deliver an empty zero vector or NaN while a sensor
  // is suspended. Neither is evidence that the phone is held level.
  if (!Number.isFinite(Math.hypot(g.x, g.y, g.z)) || (g.x === 0 && g.y === 0 && g.z === 0)) return
  setStatus('active')
  raw = [g.x, g.y, g.z]
  const a = e.acceleration
  const r = e.rotationRate
  const s = normalizer.feed({
    t: performance.now(),
    withGravity: [g.x * sign, g.y * sign, g.z * sign],
    linear: a && a.x != null && a.y != null && a.z != null ? [a.x * sign, a.y * sign, a.z * sign] : null,
    // Named alpha, beta, gamma but reported around x, y, z on both platforms.
    rotation: r && r.alpha != null && r.beta != null && r.gamma != null ? [r.alpha, r.beta, r.gamma] : null,
  })
  samples.forEach((fn) => fn(s))
}

function onOrientation(e: DeviceOrientationEvent) {
  if (!raw || e.beta == null || e.gamma == null) return
  // A few agreeing readings settle it; a single one may be mid-movement.
  signVotes += accelerationSign(raw, e.beta, e.gamma)
  if (Math.abs(signVotes) < 12) return
  sign = signVotes > 0 ? 1 : -1
  window.removeEventListener('deviceorientation', onOrientation)
}

function start() {
  if (running) return
  running = true
  setStatus('waiting')
  window.addEventListener('devicemotion', onMotion)
  window.addEventListener('deviceorientation', onOrientation)
  setTimeout(() => status === 'waiting' && setStatus('unsupported'), 2000)
}

export function initSensors() {
  if (!MotionEvent_ || !window.isSecureContext) return
  if (!MotionEvent_.requestPermission) return start()
  setStatus('ask')
  // Without a tap this never prompts; it succeeds when already allowed earlier.
  MotionEvent_.requestPermission().then((r) => r === 'granted' && start(), () => {})
}

/** Must be called straight from a tap handler. */
export async function askForMotion() {
  try {
    const asks = [MotionEvent_?.requestPermission?.(), OrientationEvent_?.requestPermission?.()]
    asks[1]?.catch(() => {})
    if ((await asks[0]) === 'granted') start()
    else setStatus('denied')
  } catch {
    setStatus('ask')
  }
}

export function preferTouch(on: boolean) {
  byTouch = on
  listeners.forEach((fn) => fn())
}

export function onSample(fn: (s: Sample) => void): () => void {
  samples.add(fn)
  return () => void samples.delete(fn)
}

const subscribe = (fn: () => void) => {
  listeners.add(fn)
  return () => void listeners.delete(fn)
}
export const useMotionStatus = () => useSyncExternalStore(subscribe, () => status)
export const usePrefersTouch = () => useSyncExternalStore(subscribe, () => byTouch)

export const pageAngle = (): number =>
  screen.orientation?.angle ?? ((window as unknown as { orientation?: number }).orientation ?? 0)
