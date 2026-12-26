import { haptic } from './phone'
import type { Fx } from './net/protocol'

/** One-shot effects. The sounds are the TV's own, as small files in public/sfx. */

let ctx: AudioContext | null = null
const NAMES = ['pop', 'tick', 'join', 'submit', 'reveal', 'correct', 'wrong', 'fanfare']
const buffers = new Map<string, AudioBuffer>()

const KEY = 'stube.quiet'
let quiet = false
try {
  quiet = localStorage.getItem(KEY) === '1'
} catch {
  /* no storage: sounds stay on */
}
export const phoneQuiet = () => quiet
export function setPhoneQuiet(v: boolean) {
  quiet = v
  try {
    localStorage.setItem(KEY, v ? '1' : '')
  } catch {
    /* only for this visit then */
  }
}

async function load(c: AudioContext, name: string) {
  try {
    const r = await fetch(`/sfx/${name}.mp3`)
    if (r.ok) buffers.set(name, await c.decodeAudioData(await r.arrayBuffer()))
  } catch {
    /* this one stays silent */
  }
}

/** Browsers only allow sound after a tap, and iOS suspends it again on lock. */
export function unlockAudioOnTap() {
  const unlock = () => {
    try {
      if (!ctx) {
        const c = (ctx = new AudioContext())
        NAMES.forEach((n) => void load(c, n))
      }
      if (ctx.state !== 'running') void ctx.resume().catch(() => {})
    } catch {
      /* no sound on this phone */
    }
  }
  window.addEventListener('pointerup', unlock, { capture: true, passive: true })
}

export function playSound(name: string) {
  const buffer = buffers.get(name)
  if (quiet || !buffer || !ctx || ctx.state !== 'running') return
  const source = ctx.createBufferSource()
  const gain = ctx.createGain()
  gain.gain.value = 0.7
  source.buffer = buffer
  source.connect(gain).connect(ctx.destination)
  source.start()
}

export function vibrate(ms: number) {
  try {
    if (navigator.vibrate) navigator.vibrate(ms)
    else haptic()
  } catch {
    /* not on this phone */
  }
}

/** iPhones have no web vibration, so a buzz is also a short shake of the screen. */
export function runFx(fx: Fx, stage: HTMLElement | null, veil: HTMLElement | null) {
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches
  if (fx.kind === 'vibrate') {
    const ms = Math.min(Math.max(Number(fx.ms) || 80, 10), 1500)
    vibrate(ms)
    if (!('vibrate' in navigator) && !calm)
      stage?.animate(
        [0, -5, 5, -4, 4, -2, 0].map((x) => ({ transform: `translateX(${x}px)` })),
        { duration: Math.max(220, ms) },
      )
  } else if (fx.kind === 'sound') {
    playSound(String(fx.name ?? 'pop'))
  } else if (fx.kind === 'flash' && veil) {
    veil.style.background = /^#[0-9a-f]{3,8}$/i.test(fx.color ?? '') ? fx.color! : '#f7f3ea'
    veil.animate([{ opacity: calm ? 0.35 : 0.85 }, { opacity: 0 }], { duration: 600, easing: 'ease-out' })
  }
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
