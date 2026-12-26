import { haptic, isIphone } from './phone'
import type { Fx } from './net/protocol'

let ctx: AudioContext | null = null
const NAMES = ['pop', 'tick', 'join', 'submit', 'reveal', 'correct', 'wrong', 'fanfare', 'whoosh']
const buffers = new Map<string, AudioBuffer>()
const playing = new Set<AudioBufferSourceNode>()
const lastSounds = new Map<string, number>()
let lastPulse = -Infinity
let lastFlash = -Infinity

function disabled(key: string) {
  try { return localStorage.getItem(key) === '1' } catch { return false }
}
function remember(key: string, off: boolean) {
  try { localStorage.setItem(key, off ? '1' : '') } catch { /* session only */ }
}
let quiet = disabled('stube.quiet')
let tactile = !disabled('stube.noHaptics')
export const phoneQuiet = () => quiet
export const phoneHaptics = () => tactile
export const supportsHaptics = () => typeof navigator.vibrate === 'function' || isIphone

function silence() {
  for (const source of playing) source.stop()
  playing.clear()
}

export function setPhoneQuiet(v: boolean) {
  quiet = v
  remember('stube.quiet', v)
  if (v) silence()
  else unlock()
}
export function setPhoneHaptics(on: boolean) {
  tactile = on
  remember('stube.noHaptics', !on)
  if (on) {
    lastPulse = -Infinity
    vibrate(25)
  } else {
    try { navigator.vibrate?.(0) } catch { /* unsupported */ }
  }
}

async function load(c: AudioContext, name: string) {
  try {
    const r = await fetch(`/sfx/${name}.mp3`)
    if (r.ok) buffers.set(name, await c.decodeAudioData(await r.arrayBuffer()))
  } catch { /* this one stays silent */ }
}

function unlock() {
  if (quiet) return
  try {
    if (!ctx) {
      const c = (ctx = new AudioContext())
      NAMES.forEach((n) => void load(c, n))
    }
    if (ctx.state !== 'running') void ctx.resume().catch(() => {})
  } catch { /* no sound on this phone */ }
}

export function unlockAudioOnTap() {
  window.addEventListener('pointerup', unlock, { capture: true, passive: true })
  window.addEventListener('keydown', unlock, { capture: true, passive: true })
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) silence()
  })
}

export function playSound(name: string) {
  const buffer = buffers.get(name)
  if (quiet || !buffer || !ctx || ctx.state !== 'running' || document.hidden) return
  const now = performance.now()
  if (now - (lastSounds.get(name) ?? -Infinity) < 85) return
  lastSounds.set(name, now)
  if (playing.size >= 4) {
    const oldest = playing.values().next().value!
    oldest.stop()
    playing.delete(oldest)
  }
  const source = ctx.createBufferSource()
  const gain = ctx.createGain()
  gain.gain.value = name === 'tick' ? 0.32 : 0.65
  source.buffer = buffer
  source.connect(gain).connect(ctx.destination)
  source.onended = () => playing.delete(source)
  playing.add(source)
  source.start()
}

/** Separate soft taps, impacts and big events without a long continuous buzz. */
export function vibrate(ms: number) {
  const now = performance.now()
  if (!tactile || document.hidden || now - lastPulse < 75) return
  lastPulse = now
  try {
    if (navigator.vibrate) navigator.vibrate(ms >= 200 ? [35, 55, 50] : Math.max(10, Math.min(ms, 65)))
    else haptic()
  } catch { /* feedback never blocks a move */ }
}

export function runFx(fx: Fx, veil: HTMLElement | null) {
  if (fx.kind === 'skate' || document.hidden) return
  if (fx.kind === 'sound') return playSound(String(fx.name ?? 'pop'))
  if (fx.kind === 'vibrate') vibrate(Number(fx.ms) || 80)
  // A quiet rim leaves instructions and touch targets still, even without vibration.
  const now = performance.now()
  if (!veil || now - lastFlash < 450) return
  lastFlash = now
  const color = fx.kind === 'flash' && /^#[0-9a-f]{6}$/i.test(fx.color ?? '') ? fx.color! : '#f6bd4b'
  veil.style.boxShadow = `inset 0 0 0 5px ${color}, inset 0 0 30px ${color}77`
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches
  veil.animate?.([{ opacity: calm ? 0.48 : 0.9 }, { opacity: 0 }], { duration: 400, easing: 'ease-out' })
}

/** Keep the screen on while playing. Browsers drop the lock when the page is hidden. */
export function keepAwake(): () => void {
  let lock: WakeLockSentinel | null = null
  let stopped = false
  let asking = false
  const ask = async () => {
    if (stopped || asking || (lock && !lock.released) || document.visibilityState !== 'visible') return
    asking = true
    try {
      const l = await navigator.wakeLock?.request('screen')
      if (stopped) void l?.release()
      else lock = l ?? null
    } catch {
      /* low battery mode or old phone; the next tap tries again */
    }
    asking = false
  }
  void ask()
  document.addEventListener('visibilitychange', ask)
  window.addEventListener('pointerup', ask, { passive: true })
  return () => {
    stopped = true
    document.removeEventListener('visibilitychange', ask)
    window.removeEventListener('pointerup', ask)
    void lock?.release().catch(() => {})
  }
}
