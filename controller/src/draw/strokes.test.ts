import { expect, it } from 'vitest'
import { encode, MAX_BYTES, simplify } from './strokes'

it('drops points on a straight line and keeps corners', () => {
  expect(simplify([0, 0, 5, 5.2, 10, 10, 10, 50, 10, 100], 1)).toEqual([0, 0, 10, 10, 10, 100])
  expect(simplify([3, 4], 1)).toEqual([3, 4])
})

it('keeps a closed circle round', () => {
  const p = Array.from({ length: 400 }, (_, i) => [500 + 300 * Math.cos(i / 63.7), 500 + 300 * Math.sin(i / 63.7)]).flat()
  const s = simplify(p, 1.2)
  expect(s.length).toBeGreaterThan(50)
  expect(s.length).toBeLessThan(140)
})

it('fits a wild scribble into the size limit', () => {
  let x = 500
  const wild = Array.from({ length: 80 }, () => ({
    c: '#1d2433',
    w: 10,
    p: Array.from({ length: 1200 }, () => (x = Math.abs((x + Math.random() * 200 - 100) % 1000))),
  }))
  const out = encode(wild)
  expect(JSON.stringify(out).length).toBeLessThan(MAX_BYTES + 100)
  expect(out.strokes.flatMap((s) => s.p).every((v) => Number.isInteger(v) && v >= 0 && v <= 1000)).toBe(true)
  const dots = Array.from({ length: 5000 }, () => ({ c: '#1d2433', w: 10, p: [1, 2] }))
  expect(JSON.stringify(encode(dots)).length).toBeLessThan(MAX_BYTES + 100)
})
