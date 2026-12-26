/**
 * Gesture maths, free of browser APIs so it can be tested with synthetic traces.
 *
 * Device axes (portrait): x to the right edge, y to the top edge, z out of the
 * screen. Rotation is right-handed in degrees per second. Time is in ms.
 *
 * Output signs: x and angle positive = right, y positive = towards the player,
 * spin positive = clockwise seen from behind the phone's lower edge.
 */

export type Vec = readonly [number, number, number]

/** One event as the browser delivers it, after the iOS sign fix. */
export type RawSample = { t: number; withGravity: Vec; linear: Vec | null; rotation: Vec | null }
export type Sample = {
  t: number
  /** unit vector pointing up, in device axes */
  up: Vec
  /** acceleration without gravity, m/s² */
  a: Vec
  /** rotation, °/s; null on phones without a gyroscope */
  w: Vec | null
}

export const clamp = (v: number, lo = 0, hi = 1) => Math.min(hi, Math.max(lo, v))
export const dot = (a: Vec, b: Vec) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
export const len = (a: Vec) => Math.hypot(a[0], a[1], a[2])
const scale = (a: Vec, k: number): Vec => [a[0] * k, a[1] * k, a[2] * k]
const add = (a: Vec, b: Vec): Vec => [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
const sub = (a: Vec, b: Vec): Vec => add(a, scale(b, -1))
const cross = (a: Vec, b: Vec): Vec => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
]
const mix = (a: Vec, b: Vec, k: number): Vec => add(scale(a, 1 - k), scale(b, k))
const unit = (a: Vec): Vec => {
  const l = len(a)
  return l > 1e-6 ? scale(a, 1 / l) : [0, 0, 1]
}
/** Smoothing factor for a time constant, whatever the sensor rate is. */
const ease = (dt: number, tau: number) => 1 - Math.exp(-dt / tau)
const deg = (rad: number) => (rad * 180) / Math.PI
const rad = (d: number) => (d * Math.PI) / 180
/** Drop a small wobble around zero without a jump at its edge. */
const deadzone = (v: number, d: number) => (Math.abs(v) <= d ? 0 : (v - Math.sign(v) * d) / (1 - d))
const round = (v: number) => Math.round(v * 1000) / 1000 || 0

/** Sensor gaps (a paused page) must not count as one huge step. */
const stepMs = (t: number, prev: number) => clamp(t - prev, 0, 60)

/**
 * iOS reports acceleration with the opposite sign from Android. The orientation
 * angles agree on both, so they tell which convention this phone uses.
 * Returns 0 when the reading is too ambiguous to say.
 */
export function accelerationSign(withGravity: Vec, beta: number, gamma: number): 1 | -1 | 0 {
  const b = rad(beta)
  const g = rad(gamma)
  const up: Vec = [-Math.cos(b) * Math.sin(g), Math.sin(b), Math.cos(b) * Math.cos(g)]
  const d = dot(unit(withGravity), up)
  return d > 0.7 ? 1 : d < -0.7 ? -1 : 0
}

/** Splits raw events into "which way is up" and "how is the hand moving it". */
export class Normalizer {
  private g: Vec | null = null
  private last = 0

  feed(r: RawSample): Sample {
    const dt = stepMs(r.t, this.last)
    this.last = r.t
    const measured = r.linear ? sub(r.withGravity, r.linear) : r.withGravity
    // Without a gyroscope gravity is only a guess: the slow part of the signal.
    this.g = this.g ? mix(this.g, measured, ease(dt, r.linear ? 40 : 300)) : measured
    return { t: r.t, up: unit(this.g), a: r.linear ?? sub(r.withGravity, this.g), w: r.rotation }
  }
}

// ---------------------------------------------------------------- swing

export type Swing = { power: number; angle: number; spin: number }

type Stroke = {
  /** rotation axis summed over the stroke, device axes and starting frame */
  axis: Vec
  world: Vec
  peak: number
  peakAt: number
  swept: number
  /** degrees the wrist turned around the phone's long axis, clockwise positive */
  twist: number
  endAt: number
}

/** Speeds in °/s. A slow putt is ~80, a relaxed curling throw ~300, a wild one 600+. */
const STROKE_START = 45
const STROKE_MIN = 60
const STROKE_MIN_SWEEP = 12
/** Only a clear swing throws by itself; a gentle one waits for the thumb. */
const AUTO_MIN = 180
const POWER_FULL = 680 // people swing harder than they think
const RECENT_MS = 1100
/**
 * Curl comes from how far the wrist turns through the swing, not how fast: an
 * angle can be dosed, a speed cannot. Every arm turns a little by itself.
 */
const TWIST_FREE = 14 // degrees
const TWIST_FULL = 85
/** 0 below the free play, then even steps up to full. */
export const curlOf = (degrees: number) => {
  const k = clamp((Math.abs(degrees) - TWIST_FREE) / (TWIST_FULL - TWIST_FREE))
  return round(Math.sign(degrees) * k) || 0
}
const PUSH_MIN = 0.45 // m/s
const PUSH_FULL = 3.2

/**
 * Lives from pressing the hold button to the throw. The phone's top points away
 * from the player; swinging it forward and up turns it around +x. A swing
 * around another axis (putting sideways) counts when it follows a backswing or
 * when the thumb lets go.
 */
export class SwingDetector {
  private last = -1
  private wPerp: Vec = [0, 0, 0]
  private cur: Stroke | null = null
  private strokes: Stroke[] = []
  private twist: { t: number; d: number }[] = []
  /** columns of the rotation from device axes to the frame at the start */
  private frame: [Vec, Vec, Vec] = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
  private up0: Vec = [0, 0, 1]
  private vel: Vec = [0, 0, 0]
  private push = { speed: 0, side: 0, t: -1e9 }
  /** 0..1, how fast the hand is moving right now, for display */
  live = 0

  /** Returns the throw once a clear forward swing is over. */
  feed(s: Sample): Swing | null {
    if (this.last < 0) {
      this.last = s.t
      this.up0 = s.up
      return null
    }
    const dt = stepMs(s.t, this.last)
    this.last = s.t
    this.trackPush(s, dt)
    if (!s.w) {
      this.live = clamp(this.push.t > s.t - 200 ? this.push.speed / PUSH_FULL : 0)
      return this.push.speed > 1 && this.velForward(s) < this.push.speed * 0.5 ? this.fromPush() : null
    }

    this.turn(s.w, dt)
    this.twist.push({ t: s.t, d: (s.w[1] * dt) / 1000 })
    while (this.twist[0].t < s.t - 1500) this.twist.shift()

    // The turn around the long axis is wrist twist, not swing.
    this.wPerp = mix(this.wPerp, [s.w[0], 0, s.w[2]], ease(dt, 20))
    const speed = len(this.wPerp)
    this.live = clamp((speed - 40) / (POWER_FULL - 40))

    const c = this.cur
    if (c && (dot(this.wPerp, c.axis) < 0 || speed < Math.max(c.peak * 0.45, STROKE_START * 0.7))) {
      c.endAt = s.t
      this.cur = null
      if (c.peak >= STROKE_MIN && c.swept >= STROKE_MIN_SWEEP) {
        const throws = c.peak >= AUTO_MIN && this.isForward(c, this.strokes.at(-1), true)
        this.strokes.push(c)
        if (throws) return this.fromStroke(c)
      }
    }
    if (!this.cur && speed > STROKE_START)
      this.cur = { axis: [0, 0, 0], world: [0, 0, 0], peak: 0, peakAt: s.t, swept: 0, endAt: 0, twist: this.twist.filter((e) => e.t > s.t - 90 && e.t < s.t).reduce((n, e) => n + e.d, 0) }
    if (this.cur) {
      const k = this.cur
      const part = scale(this.wPerp, dt / 1000)
      k.axis = add(k.axis, part)
      k.world = add(k.world, this.toStart(part))
      k.swept += (speed * dt) / 1000
      k.twist += (s.w[1] * dt) / 1000
      if (speed > k.peak) {
        k.peak = speed
        k.peakAt = s.t
      }
    }
    return null
  }

  /** The thumb let go: throw with the best recent forward stroke, or not at all. */
  release(): Swing | null {
    const now = this.last
    if (this.cur) this.cur.endAt = now
    const all = this.cur ? [...this.strokes, this.cur] : this.strokes
    let best: Stroke | null = null
    all.forEach((k, i) => {
      if (k.endAt < now - RECENT_MS || k.peak < STROKE_MIN || k.swept < STROKE_MIN_SWEEP) return
      if (this.isForward(k, all[i - 1], false) && (!best || k.peak > best.peak)) best = k
    })
    if (best) return this.fromStroke(best)
    return this.push.speed >= PUSH_MIN && this.push.t > now - RECENT_MS ? this.fromPush() : null
  }

  private isForward(k: Stroke, prev: Stroke | undefined, strict: boolean): boolean {
    const dir = unit(k.axis)
    if (dir[0] > 0.6) return true
    // The way back down is never the throw.
    if (dir[0] < -0.6) return false
    const back = prev && prev.endAt > k.peakAt - 2000 && dot(unit(prev.axis), dir) < -0.5
    return !!back || (!strict && !prev)
  }

  private fromStroke(k: Stroke): Swing {
    return {
      power: round(clamp((k.peak - 40) / (POWER_FULL - 40), 0.05)),
      angle: round(this.heading(k)),
      spin: curlOf(k.twist),
    }
  }

  /** Where the swing went, compared with where the phone pointed at the start. */
  private heading(k: Stroke): number {
    const level = (v: Vec) => sub(v, scale(this.up0, dot(v, this.up0)))
    const ref = level([1, 0, 0])
    const axis = level(k.world)
    if (len(ref) < 0.3 || len(axis) < 1e-3) return 0
    let left = deg(Math.atan2(dot(cross(ref, axis), this.up0), dot(ref, axis)))
    // Swings to the side turn around another axis; judge them against that one.
    left -= Math.round(left / 90) * 90
    return deadzone(clamp(-left / 40, -1, 1), 0.1)
  }

  private toStart(v: Vec): Vec {
    const [x, y, z] = this.frame
    return add(add(scale(x, v[0]), scale(y, v[1])), scale(z, v[2]))
  }

  private turn(w: Vec, dt: number) {
    const angle = rad(len(w)) * (dt / 1000)
    if (angle < 1e-6) return
    const n = unit(w)
    const c = Math.cos(angle)
    const s = Math.sin(angle)
    // Rodrigues' formula on each device axis, then into the starting frame.
    const spun = ([[1, 0, 0], [0, 1, 0], [0, 0, 1]] as Vec[]).map((e) =>
      this.toStart(add(add(scale(e, c), scale(cross(n, e), s)), scale(n, dot(n, e) * (1 - c)))),
    )
    this.frame = spun as [Vec, Vec, Vec]
  }

  // Pushing the flat phone forward, or a phone without a gyroscope.
  private trackPush(s: Sample, dt: number) {
    this.vel = add(scale(this.vel, Math.exp(-dt / 600)), scale(s.a, dt / 1000))
    const f = this.velForward(s)
    if (f > this.push.speed || s.t - this.push.t > RECENT_MS)
      this.push = { speed: Math.max(f, 0), side: this.vel[0], t: s.t }
  }
  private velForward(s: Sample): number {
    const flat = sub([0, 1, 0], scale(s.up, s.up[1]))
    // Hanging straight down, "forward" is where the screen faces.
    return len(flat) > 0.5 ? dot(this.vel, unit(flat)) : dot(this.vel, [0, 0, 1])
  }
  private fromPush(): Swing {
    const angle = deg(Math.atan2(this.push.side, Math.max(this.push.speed, 0.01))) / 40
    return { power: round(clamp(this.push.speed / PUSH_FULL, 0.05)), angle: round(deadzone(clamp(angle, -1, 1), 0.1)), spin: 0 }
  }
}

// ---------------------------------------------------------------- yank

const YANK_START = 7 // m/s² upwards, beyond gravity
const YANK_FULL = 30

export class YankDetector {
  private last = -1
  private t0 = 0
  private energy = 0
  private vUp = 0
  private peak = 0
  private peakFrom = 0
  /** 0..1, how calm the phone is */
  still = 1

  /** Returns the strength of a sharp upward jerk. */
  feed(s: Sample): number | null {
    if (this.last < 0) {
      this.last = this.t0 = s.t
      return null
    }
    const dt = stepMs(s.t, this.last)
    this.last = s.t
    const wobble = len(s.a) + (s.w ? len(s.w) / 60 : 0)
    this.energy += (wobble * wobble - this.energy) * ease(dt, 350)
    this.still = clamp(1 - (Math.sqrt(this.energy) - 0.2) / 3)

    const up = dot(s.a, s.up)
    // Stopping a downward move also accelerates upwards; the speed tells them apart.
    this.vUp = this.vUp * Math.exp(-dt / 1200) + (up * dt) / 1000
    if (s.t - this.t0 < 300) return null // still settling after the last screen
    if (up > YANK_START && up > this.peak) {
      if (!this.peak) this.peakFrom = s.t
      this.peak = up
    }
    if (this.peak && (up < this.peak * 0.5 || s.t - this.peakFrom > 250)) {
      const peak = this.peak
      this.peak = 0
      if (this.vUp > 0.4) return round(clamp(0.15 + (0.85 * (peak - YANK_START)) / (YANK_FULL - YANK_START)))
    }
    return null
  }
}

// ---------------------------------------------------------------- tilt and steady

const leaning = (sin: number) => deg(Math.asin(clamp(sin, -1, 1)))

/** Edge of the phone that is the top of a landscape picture: +1 right edge, -1 left edge. */
export type Landscape = 1 | -1

/**
 * Phone held like a steering wheel. The picture stays level, whichever way round
 * the phone is held and whether or not the browser rotates the page.
 */
export class TiltSteering {
  top: Landscape | 0 = 0
  private neutral: number | null = null
  private settle = 0
  private x = 0
  private y = 0
  private last = -1

  /** pageAngle: screen.orientation.angle, used while the phone lies flat. */
  feed(s: Sample, pageAngle = 0): { x: number; y: number } {
    const [ux, uy] = s.up
    if (!this.top) {
      if (Math.abs(ux) > 0.4 && Math.abs(ux) > Math.abs(uy)) this.top = ux > 0 ? 1 : -1
      else if (pageAngle === 90) this.top = 1
      else if (pageAngle === 270 || pageAngle === -90) this.top = -1
      else return { x: 0, y: 0 } // still upright: wait until it is turned
    } else if (ux * this.top < -0.6) {
      this.top = this.top === 1 ? -1 : 1
      this.neutral = null
    }
    const dt = this.last < 0 ? 0 : stepMs(s.t, this.last)
    this.last = s.t
    // The picture's right edge is the phone's -y (top = +x) or +y edge.
    const right = -this.top * uy
    const pitch = deg(Math.atan2(s.up[2], Math.max(this.top * ux, 0.05)))
    // However the player holds it is "straight ahead", once the phone has come round.
    if (this.neutral == null) this.settle = 1200
    this.settle -= dt
    this.neutral = this.neutral == null ? pitch : this.settle > 0 ? this.neutral + (pitch - this.neutral) * ease(dt, 250) : this.neutral
    const k = this.x === 0 && this.y === 0 ? 1 : ease(dt, 50)
    this.x += (clamp(leaning(-right) / 38, -1, 1) - this.x) * k
    this.y += (clamp((this.neutral - pitch) / 30, -1, 1) - this.y) * k
    return { x: round(deadzone(this.x, 0.05)), y: round(deadzone(this.y, 0.1)) }
  }
}

/** Phone held flat like a tray: x to the right, y towards the player. */
export function trayTilt(s: Sample, pageAngle = 0): { x: number; y: number } {
  const [ux, uy] = s.up
  const [right, top] =
    pageAngle === 90 ? [-uy, ux] : pageAngle === 270 || pageAngle === -90 ? [uy, -ux] : pageAngle === 180 ? [-ux, -uy] : [ux, uy]
  return { x: round(clamp(leaning(-right) / 30, -1, 1)), y: round(clamp(leaning(top) / 30, -1, 1)) }
}

// ---------------------------------------------------------------- cup

/** Chocolate in a full cup: it swings after every tilt and jolt, like a pendulum. */
export class CupMeter {
  /** how the surface leans, 1 = 30 degrees; x right, y towards the player */
  x = 0
  y = 0
  /** height of the wave, 1 = far over the rim */
  wave = 0
  /** how much the phone moves at all */
  moving = 0
  private vx = 0
  private vy = 0
  private rest: { x: number; y: number } | null = null
  private last = -1

  feed(s: Sample, pageAngle = 0) {
    const tray = trayTilt(s, pageAngle)
    const dt = this.last < 0 ? 0 : stepMs(s.t, this.last)
    this.last = s.t
    // Nobody holds a phone perfectly level: how it is held for a while counts as level, within reason.
    this.rest ??= { ...tray }
    this.rest.x += (tray.x - this.rest.x) * ease(dt, 3500)
    this.rest.y += (tray.y - this.rest.y) * ease(dt, 3500)
    const far = Math.hypot(this.rest.x, this.rest.y)
    if (far > 0.75) {
      this.rest.x *= 0.75 / far
      this.rest.y *= 0.75 / far
    }
    // A push to the right throws the chocolate to the left.
    const turn = rad(pageAngle)
    const right = s.a[0] * Math.cos(turn) - s.a[1] * Math.sin(turn)
    const front = -(s.a[0] * Math.sin(turn) + s.a[1] * Math.cos(turn))
    const dx = tray.x - this.rest.x - right / 4.9
    const dy = tray.y - this.rest.y - front / 4.9
    const w = 2 * Math.PI * 1.9
    const steps = Math.max(1, Math.ceil(dt / 8))
    const h = dt / 1000 / steps
    for (let i = 0; i < steps; i++) {
      this.vx += (w * w * (dx - this.x) - 2 * 0.28 * w * this.vx) * h
      this.vy += (w * w * (dy - this.y) - 2 * 0.28 * w * this.vy) * h
      this.x += this.vx * h
      this.y += this.vy * h
    }
    const jolt = Math.abs(dot(s.a, s.up)) / 9.81
    this.wave = Math.min(3, Math.hypot(this.x, this.y) / 0.62 + 0.35 * jolt)
    const now = len(s.a) / 4 + (s.w ? len(s.w) / 90 : 0)
    this.moving += (now - this.moving) * ease(dt, 120)
  }
}

// ---------------------------------------------------------------- touch

/** Rubbing: 0..1 from how far the finger travels, in screen widths per second. */
export class RubMeter {
  constructor(private readonly releaseMs = 260) {}
  value = 0
  private path = 0
  move(dist: number, width: number) {
    this.path += dist / Math.max(width, 1)
  }
  tick(dt: number): number {
    const speed = dt > 0 ? (this.path * 1000) / dt : 0
    this.path = 0
    const want = clamp(speed / 3.5)
    this.value += (want - this.value) * ease(dt, want > this.value ? 120 : this.releaseMs)
    return (this.value = this.value < 0.01 ? 0 : round(this.value))
  }
}

/** Hold to charge: rises to full and falls again, so waiting never means "too far". */
export const charge = (ms: number, rise = 1500) => {
  const k = (ms / rise) % 2
  return round(k < 1 ? k : 2 - k)
}

/** Finger moved sideways, in px, as curl. */
export const slideCurl = (dx: number) => round(deadzone(clamp(dx / 130, -1, 1), 0.12))

/** Upward flick: strength from its speed in screen heights per second. */
export function flickStrength(points: { t: number; y: number }[], height: number): number | null {
  const end = points.at(-1)
  if (!end) return null
  const start = points.find((p) => p.t >= end.t - 120)
  if (!start || end.t <= start.t) return null
  const speed = (((start.y - end.y) / height) * 1000) / (end.t - start.t)
  return speed < 0.7 ? null : round(clamp(0.15 + (0.85 * (speed - 0.7)) / 3.3))
}

/** How much the whole phone is being moved, 0 = lying still, 1 = shaken hard. */
export class RunMeter {
  value = 0
  private last = -1
  feed(s: Sample): number {
    const dt = this.last < 0 ? 0 : stepMs(s.t, this.last)
    this.last = s.t
    const now = clamp(len(s.a) / 9 + (s.w ? len(s.w) / 900 : 0), 0, 1)
    this.value += (now - this.value) * ease(dt, now > this.value ? 110 : 170)
    return this.value
  }
}
