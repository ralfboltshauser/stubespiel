import { describe, expect, it } from 'vitest'
import {
  accelerationSign, charge, CupMeter, flickStrength, Normalizer, RubMeter, RunMeter, SwingDetector, TiltSteering, trayTilt, YankDetector,
  type Sample, type Swing, type Vec,
} from './gestures'

const HZ = 60
const DT = 1000 / HZ
const G = 9.81

/** A hand that turns the phone by given rates (°/s) and pushes it (m/s²). */
class Hand {
  t = 1000
  out: Sample[] = []
  constructor(public up: Vec) {}
  /** half-sine burst covering `degrees` around `axis` */
  turn(axis: Vec, degrees: number, ms: number) {
    const peak = (degrees * Math.PI) / 2 / (ms / 1000)
    return this.run(ms, (k) => ({ w: axis.map((c) => c * peak * Math.sin(Math.PI * k)) as unknown as Vec }))
  }
  hold(ms: number) {
    // a hand is never quite still
    return this.run(ms, (_, i) => ({ w: [Math.sin(i * 1.3) * 6, Math.sin(i * 2.1) * 5, Math.cos(i * 1.7) * 6], a: [0.1 * Math.sin(i), 0.1, 0] }))
  }
  push(dir: Vec, peak: number, ms: number) {
    return this.run(ms, (k) => ({ a: dir.map((c) => c * peak * Math.sin(Math.PI * k)) as unknown as Vec }))
  }
  run(ms: number, f: (k: number, i: number) => { w?: Vec; a?: Vec }) {
    const n = Math.round(ms / DT)
    for (let i = 0; i < n; i++) {
      const { w = [0, 0, 0], a = [0, 0, 0] } = f((i + 0.5) / n, i)
      const r = w.map((v) => ((v * Math.PI) / 180) * (DT / 1000))
      const [x, y, z] = this.up
      const u = [x - (r[1] * z - r[2] * y), y - (r[2] * x - r[0] * z), z - (r[0] * y - r[1] * x)]
      const l = Math.hypot(...u)
      this.up = [u[0] / l, u[1] / l, u[2] / l]
      this.t += DT
      this.out.push({ t: this.t, up: this.up, a, w })
    }
    return this
  }
}

function play(samples: Sample[], letGo = true): { auto: Swing | null; released: Swing | null } {
  const d = new SwingDetector()
  for (const s of samples) {
    const r = d.feed(s)
    if (r) return { auto: r, released: null }
  }
  return { auto: null, released: letGo ? d.release() : null }
}

const LEVEL: Vec = [0, 0.3, 0.954] // phone in front of the body, top slightly up

describe('swing', () => {
  const curl = (deg: number, ms = 350) => new Hand(LEVEL).hold(300).turn([-1, 0, 0], 60, 600).hold(100).turn([1, 0, 0], deg, ms).hold(200)

  it('throws by itself after backswing and forward swing', () => {
    const { auto } = play(curl(90).out)
    expect(auto).not.toBeNull()
    expect(auto!.power).toBeGreaterThan(0.4)
    expect(auto!.power).toBeLessThan(0.9)
    expect(Math.abs(auto!.angle)).toBeLessThan(0.1)
    expect(auto!.spin).toBe(0)
  })
  it('gives more power to a faster swing', () => {
    const slow = play(curl(80, 500).out).auto!
    const fast = play(curl(80, 250).out).auto!
    expect(fast.power).toBeGreaterThan(slow.power + 0.2)
  })
  it('ignores holding still, raising the arm slowly and a lone backswing', () => {
    expect(play(new Hand(LEVEL).hold(3000).out)).toEqual({ auto: null, released: null })
    expect(play(new Hand(LEVEL).turn([1, 0, 0], 20, 900).hold(100).out)).toEqual({ auto: null, released: null })
    expect(play(new Hand(LEVEL).hold(200).turn([-1, 0, 0], 70, 400).hold(100).out)).toEqual({ auto: null, released: null })
  })
  it('needs the thumb for a gentle putt, and forgets it after a pause', () => {
    const putt = new Hand([0, -0.95, 0.3]).hold(200).turn([-1, 0, 0], 25, 500).turn([1, 0, 0], 35, 550)
    const { auto, released } = play(putt.out)
    expect(auto).toBeNull()
    expect(released!.power).toBeGreaterThan(0.05)
    expect(released!.power).toBeLessThan(0.3)
    expect(play(putt.hold(1500).out).released).toBeNull()
  })
  it('releasing in the middle of the swing counts', () => {
    const h = new Hand(LEVEL).hold(200).turn([1, 0, 0], 90, 350)
    const cut = h.out.slice(0, -8)
    expect(play(cut).released!.power).toBeGreaterThan(0.4)
  })
  it('accepts a sideways swing only after its backswing', () => {
    const h = new Hand([0, -0.98, 0.2]).hold(200).turn([0, 0, -1], 50, 500)
    expect(play(h.out, false).auto).toBeNull()
    const s = play(h.turn([0, 0, 1], 70, 300).hold(200).out).auto!
    expect(s.power).toBeGreaterThan(0.3)
    expect(Math.abs(s.angle)).toBeLessThan(0.3)
  })
  it('reports the direction: turned to the right before swinging', () => {
    const aim = (yaw: number) => play(new Hand([0, 0, 1]).hold(100).turn([0, 0, 1], yaw, 700).hold(200).turn([1, 0, 0], 80, 300).hold(200).out).auto!.angle
    expect(aim(-25)).toBeGreaterThan(0.4) // clockwise from above = right
    expect(aim(25)).toBeLessThan(-0.4)
    expect(Math.abs(aim(-25) + aim(25))).toBeLessThan(0.15)
  })
  // a swing of 95° with the wrist turning `twist` degrees along the way
  const twisted = (twist: number, ms = 330) => {
    const h = new Hand(LEVEL).hold(200).turn([-1, 0, 0], 50, 500).hold(80)
    const rate = (deg: number, k: number) => ((deg * Math.PI) / 2 / (ms / 1000)) * Math.sin(Math.PI * k)
    h.run(ms, (k) => {
      // the swing stays in the same plane of the room while the phone turns under it
      const a = (((twist * (1 - Math.cos(Math.PI * k))) / 2) * Math.PI) / 180
      const w = rate(95, k)
      return { w: [w * Math.cos(a), rate(twist, k), w * Math.sin(a)] }
    })
    return play(h.hold(200).out).auto
  }
  it('curls by how far the wrist turns, in even steps', () => {
    const got = [0, 25, 45, 65, 85, 105].map((d) => twisted(d)!.spin)
    expect(got[0]).toBe(0)
    expect(got[1]).toBeLessThan(0.25)
    expect(got[2]).toBeGreaterThan(0.25)
    expect(got[2]).toBeLessThan(0.55)
    expect(got[3]).toBeGreaterThan(got[2] + 0.15)
    expect(got[5]).toBeGreaterThan(0.85)
    expect(twisted(-65)!.spin).toBeCloseTo(-got[3], 1)
  })
  it('gives the same curl for slow and fast swings, and twisting leaves the power alone', () => {
    const [slow, fast] = [twisted(60, 420)!, twisted(60, 240)!]
    expect(Math.abs(slow.spin - fast.spin)).toBeLessThan(0.12)
    expect(Math.abs(twisted(80)!.power - twisted(0)!.power)).toBeLessThan(0.08)
  })
  it('ignores the small turn every arm makes', () => {
    expect(twisted(12)!.spin).toBe(0)
    expect(twisted(-12)!.spin).toBe(0)
  })
  it('accepts pushing the flat phone forward, also without a gyroscope', () => {
    const h = () => new Hand([0, 0, 1]).hold(200).push([0, 1, 0], 7, 350).push([0, -1, 0], 3, 100)
    const s = play(h().out).released!
    expect(s.power).toBeGreaterThan(0.3)
    expect(s.angle).toBe(0)
    const noGyro = h().push([0, -1, 0], 7, 300).out.map((e) => ({ ...e, w: null }))
    expect(play(noGyro).auto!.power).toBeGreaterThan(0.3)
  })
  it('works at 30 Hz and across a sensor gap', () => {
    expect(play(curl(90).out.filter((_, i) => i % 2 === 0)).auto!.power).toBeGreaterThan(0.35)
    const gap = curl(90).out.map((s, i) => (i > 40 ? { ...s, t: s.t + 4000 } : s))
    expect(play(gap).auto).not.toBeNull()
  })
})

describe('yank', () => {
  const run = (out: Sample[]) => {
    const d = new YankDetector()
    const hits: number[] = []
    for (const s of out) {
      const r = d.feed(s)
      if (r != null) hits.push(r)
    }
    return { hits, still: d.still }
  }
  it('is calm when held and restless when shaken', () => {
    expect(run(new Hand(LEVEL).hold(1500).out).still).toBeGreaterThan(0.9)
    expect(run(new Hand(LEVEL).run(1500, (_, i) => ({ a: [4 * Math.sin(i), 4 * Math.cos(i), 0] })).out).still).toBeLessThan(0.2)
  })
  it('reports one jerk, stronger when sharper', () => {
    const jerk = (p: number) => run(new Hand([0, 0, 1]).hold(600).push([0, 0, 1], p, 160).push([0, 0, -1], p, 160).hold(400).out).hits
    expect(jerk(14)).toHaveLength(1)
    expect(jerk(26)).toHaveLength(1)
    expect(jerk(26)[0]).toBeGreaterThan(jerk(14)[0])
  })
  it('ignores a slow lift and lowering the phone with a hard stop', () => {
    expect(run(new Hand([0, 0, 1]).hold(500).push([0, 0, 1], 4, 500).out).hits).toHaveLength(0)
    expect(run(new Hand([0, 0, 1]).hold(500).push([0, 0, -1], 12, 180).push([0, 0, 1], 12, 180).hold(300).out).hits).toHaveLength(0)
  })
})

describe('tilt', () => {
  const at = (up: Vec, t: number): Sample => ({ t, up, a: [0, 0, 0], w: null })
  const settle = (d: TiltSteering, up: Vec, from: number, angle = 0) => {
    let r = { x: 0, y: 0 }
    for (let i = 0; i < 60; i++) r = d.feed(at(up, from + i * DT), angle)
    return r
  }
  const turned = (top: 1 | -1, right: number, back = 0.4): Vec => {
    // wheel turned clockwise by `right` degrees, phone leaning back
    const a = (right * Math.PI) / 180
    const k = Math.sqrt(1 - back * back)
    return [top * Math.cos(a) * k, top * Math.sin(a) * k, back]
  }
  it('waits until the phone is turned sideways', () => {
    const d = new TiltSteering()
    expect(settle(d, [0, 0.9, 0.43], 0)).toEqual({ x: 0, y: 0 })
    expect(d.top).toBe(0)
  })
  it.each([1, -1] as const)('steers right for a clockwise turn, held either way (%i)', (top) => {
    const d = new TiltSteering()
    expect(settle(d, turned(top, 0), 0).x).toBe(0)
    expect(settle(d, turned(top, 20), 1000).x).toBeGreaterThan(0.35)
    expect(settle(d, turned(top, -20), 2000).x).toBeLessThan(-0.35)
    expect(settle(d, turned(top, 60), 3000).x).toBe(1)
    expect(settle(d, turned(top, 0), 4000)).toEqual({ x: 0, y: 0 })
  })
  it('takes its neutral pitch after the phone has come round, not on the way', () => {
    const d = new TiltSteering()
    for (let i = 0; i < 20; i++) d.feed(at([0.45 + i * 0.02, 0.3, 0.84 - i * 0.02], i * DT))
    expect(settle(d, turned(1, 0, 0.4), 400).y).toBe(0)
    settle(d, turned(1, 0, 0.4), 1400)
    expect(settle(d, turned(1, 0, 0.75), 2400).y).toBeLessThan(-0.5) // leaning back
    expect(settle(d, turned(1, 0, 0), 3400).y).toBeGreaterThan(0.5)
  })
  it('uses the page rotation when the phone lies flat', () => {
    const d = new TiltSteering()
    settle(d, [0, 0, 1], 0, 90)
    expect(d.top).toBe(1)
    // right edge of the picture (device -y) goes down
    expect(settle(d, [0.05, 0.4, 0.91], 1000, 90).x).toBeGreaterThan(0.4)
  })
  it('tray: the lower side is positive', () => {
    expect(trayTilt(at([0, 0, 1], 0))).toEqual({ x: 0, y: 0 })
    expect(trayTilt(at([-0.3, 0, 0.95], 0)).x).toBeGreaterThan(0.4)
    expect(trayTilt(at([0, 0.3, 0.95], 0)).y).toBeGreaterThan(0.4)
    expect(trayTilt(at([0, 0.3, 0.95], 0), 90).x).toBeGreaterThan(0.4)
  })
})

describe('sensor readings', () => {
  it('finds the iOS sign from the orientation angles', () => {
    // upright phone: beta 90
    expect(accelerationSign([0, G, 0], 90, 0)).toBe(1)
    expect(accelerationSign([0, -G, 0], 90, 0)).toBe(-1)
    expect(accelerationSign([0, 0, -G], 0, 0)).toBe(-1)
    expect(accelerationSign([-G * 0.5, 0, G * 0.866], 0, 30)).toBe(1)
    expect(accelerationSign([G, 0, 0], 0, 0)).toBe(0)
  })
  it('separates gravity from movement, with and without a gyroscope', () => {
    const n = new Normalizer()
    let s = n.feed({ t: 0, withGravity: [0, 0, G], linear: [0, 0, 0], rotation: [0, 0, 0] })
    s = n.feed({ t: 16, withGravity: [0, 8, G], linear: [0, 8, 0], rotation: [0, 0, 0] })
    expect(s.up[2]).toBeCloseTo(1)
    expect(s.a[1]).toBe(8)
    const plain = new Normalizer()
    for (let t = 0; t < 1000; t += 16) s = plain.feed({ t, withGravity: [0, 0, G], linear: null, rotation: null })
    s = plain.feed({ t: 1016, withGravity: [0, 8, G], linear: null, rotation: null })
    expect(s.a[1]).toBeGreaterThan(7)
    expect(s.up[2]).toBeGreaterThan(0.99)
  })
})

describe('touch fallbacks', () => {
  it('charging goes up and comes back down', () => {
    expect(charge(0)).toBe(0)
    expect(charge(750)).toBe(0.5)
    expect(charge(1500)).toBe(1)
    expect(charge(2250)).toBe(0.5)
  })
  it('flick: only a quick upward one counts', () => {
    const move = (speed: number) => Array.from({ length: 12 }, (_, i) => ({ t: i * 16, y: 500 - speed * i * 16 }))
    expect(flickStrength(move(2), 600)!).toBeGreaterThan(0.5)
    expect(flickStrength(move(0.2), 600)).toBeNull()
    expect(flickStrength(move(-2), 600)).toBeNull()
  })
  it('rubbing rises with speed and fades away', () => {
    const m = new RubMeter()
    for (let i = 0; i < 20; i++) {
      m.move(70, 390)
      m.tick(50)
    }
    expect(m.value).toBeGreaterThan(0.9)
    for (let i = 0; i < 40; i++) m.tick(50)
    expect(m.value).toBe(0)
  })
})

describe('cup', () => {
  /** highest wave over the last second, sampled at 60 Hz */
  const pour = (at: (t: number) => { a?: Vec; up?: Vec }, secs = 5) => {
    const m = new CupMeter()
    let top = 0
    for (let t = 0; t < secs * 1000; t += DT) {
      const s = at(t / 1000)
      m.feed({ t: 1000 + t, up: s.up ?? [0, 0, 1], a: s.a ?? [0, 0, 0], w: [0, 0, 0] })
      if (t > (secs - 1) * 1000) top = Math.max(top, m.wave)
    }
    return { top, m }
  }
  const lean = (d: number): Vec => [-Math.sin((d * Math.PI) / 180), 0, Math.cos((d * Math.PI) / 180)]
  it('a calm hand spills nothing, even if it does not hold quite level', () => {
    expect(pour(() => ({})).top).toBe(0)
    expect(pour((t) => ({ up: lean(12 + 0.8 * Math.sin(t * 5)) })).top).toBeLessThan(0.34)
  })
  it('a careful step is safe, a hasty one is not', () => {
    const step = (k: number) => pour((t) => ({ a: [k * Math.sin(t * 9), 0, k * Math.sin(t * 18)] })).top
    expect(step(0.35)).toBeLessThan(0.34)
    expect(step(1.6)).toBeGreaterThan(0.34)
    expect(step(5)).toBeGreaterThan(0.8)
  })
  it('a nudge makes a wave that calms down again', () => {
    const nudge = (secs: number) => pour((t) => ({ a: t > 1 && t < 1.15 ? [9, 0, 0] : [0, 0, 0] }), secs).top
    expect(nudge(1.6)).toBeGreaterThan(0.8)
    expect(nudge(5)).toBeLessThan(0.05)
  })
  it('a cup held upright runs out', () => {
    expect(pour(() => ({ up: [0, 1, 0] }), 8).top).toBeGreaterThan(0.34)
  })
})


describe('run and skating', () => {
  it('distinguishes ordinary hand tremor from brisk motion even without a gyroscope', () => {
    for (const rate of [20, 30, 60, 120]) {
      const meter = new RunMeter()
      const dt = 1000 / rate
      let t = 0
      const move = (ms: number, strength: number) => {
        for (let i = 0; i < ms / dt; i++) {
          t += dt
          meter.feed({ t, up: LEVEL, a: [strength * Math.sin(t / 50), 0, 0], w: null })
        }
        return meter.value
      }
      expect(move(600, 0.2)).toBeLessThan(0.06)
      expect(move(900, 12)).toBeGreaterThan(0.5)
      expect(move(600, 0.2)).toBeLessThan(0.06)
    }
  })

  it('stops promptly on finger release without altering the curling broom', () => {
    const rub = new RubMeter(170)
    for (let frame = 0; frame < 20; frame++) {
      rub.move(60, 320)
      rub.tick(50)
    }
    expect(rub.value).toBeGreaterThan(0.9)
    for (let frame = 0; frame < 10; frame++) rub.tick(50)
    expect(rub.value).toBeLessThan(0.06)
  })
})
