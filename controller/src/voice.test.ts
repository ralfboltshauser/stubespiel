import { describe, expect, it } from 'vitest'
import { RATE, toBackwards } from './voice'

/** Silence, a low tone, a high tone, silence. */
function song(rate: number) {
  const out = new Float32Array(rate * 3)
  for (let i = 0; i < out.length; i++) {
    const t = i / rate
    if (t > 0.8 && t < 1.4) out[i] = 0.1 * Math.sin(2 * Math.PI * 200 * t)
    if (t >= 1.4 && t < 2) out[i] = 0.1 * Math.sin(2 * Math.PI * 800 * t)
  }
  return out
}
const pitch = (x: Int16Array) => {
  let n = 0
  for (let i = 1; i < x.length; i++) if (x[i - 1] < 0 !== x[i] < 0) n++
  return (n / 2) * (RATE / x.length)
}

describe('voice', () => {
  for (const rate of [44100, 48000])
    it(`turns a take round at ${rate} Hz`, () => {
      const c = toBackwards([song(rate)], rate)
      expect(c.length / RATE).toBeCloseTo(1.44, 1) // silence is gone
      expect(pitch(c.slice(4000, 8000))).toBeCloseTo(800, -2)
      expect(pitch(c.slice(-8000, -4000))).toBeCloseTo(200, -2)
      expect(Math.max(...c)).toBeGreaterThan(28000)
    })
  it('knows when nobody sang', () => {
    expect(toBackwards([new Float32Array(48000)], 48000).length).toBe(0)
  })
})
