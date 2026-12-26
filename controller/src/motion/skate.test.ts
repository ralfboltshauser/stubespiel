import { describe, expect, it } from 'vitest'
import { SkateSignal } from './skate'
import { trayTilt, type Vec } from './gestures'
import type { SkateReceipt } from '../net/protocol'

const ack: SkateReceipt = { t: 'fx', kind: 'skate', v: 42, x: -0.7, stamp: 100, cue: 1, left: true, right: false }

describe('skating feedback', () => {
  it('reports the lower edge in either orientation, without changing the tray scale', () => {
    const sensor = new SkateSignal(42, false, 0)
    const tilt = (up: Vec, angle: number) => trayTilt({ t: 0, up, a: [0, 0, 0], w: null }, angle).x
    const k = Math.sin(18 * Math.PI / 180)
    for (const x of [tilt([-k,0,0.95],0), tilt([0,k,0.95],90), tilt([0,-k,0.95],270)]) {
      expect(x).toBeCloseTo(0.6)
      expect(sensor.local(x)).toBeCloseTo(1)
      expect(sensor.local(-x)).toBeCloseTo(-1)
      expect(sensor.packet(33, 30, x)).toMatchObject({ stamp: 30, x, touch: 0 })
    }
  })

  it('keeps live motion separate from a real receipt and expires each independently', () => {
    const s = new SkateSignal(42, false, 0)
    expect(s.packet(100, 99, -0.42)).not.toBeNull()
    expect(s.status(100, true)).toMatchObject({ sensor: 'live', tv: 'waiting', x: undefined, left: false })
    expect(s.status(501, true).tv).toBe('missing')
    s.confirm(ack, 502)
    expect(s.status(503, true)).toMatchObject({ tv: 'live', x: -0.7, left: true, cue: 1 })
    expect(s.packet(504, 99, -0.42)).toBeNull()
    expect(s.status(504, false).sensor).toBe('missing')
    expect(s.status(602, false)).toMatchObject({ tv: 'missing', x: undefined, left: true, cue: 0 })
    expect(s.packet(650, 641, 0.1)).not.toBeNull()
  })

  it('ignores delayed, reordered and previous-view receipts, including after a switch', () => {
    const s = new SkateSignal(42, true, 90)
    for (const bad of [{ v: 41 }, { stamp: 89 }, { stamp: 700 }, { x: NaN }]) s.confirm({ ...ack, ...bad }, 130)
    s.confirm(ack, 601)
    expect(s.status(602, true).left).toBe(false)
    s.confirm({ ...ack, stamp: 620, right: true }, 640)
    s.confirm({ ...ack, stamp: 610 }, 650)
    expect(s.status(660, true).right).toBe(true)
    expect(s.packet(1000, -Infinity, 0.6)).toMatchObject({ x: 0.6, touch: 1 })
    expect(s.local(0.6)).toBe(0.6)
    expect(s.packet(1050, -Infinity, 0)?.x).toBe(0)
  })
})
