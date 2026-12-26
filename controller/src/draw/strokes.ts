import type { Stroke } from '../net/protocol'

/** Drawing geometry in 0..1000 units on a square. */

export const MAX_BYTES = 58_000

/** Ramer-Douglas-Peucker on a flat [x0,y0,x1,y1,…] list, iterative for long strokes. */
export function simplify(p: number[], eps: number): number[] {
  const n = p.length / 2
  if (n < 3) return p.slice()
  const keep = new Uint8Array(n)
  keep[0] = keep[n - 1] = 1
  const todo: [number, number][] = [[0, n - 1]]
  while (todo.length) {
    const [a, b] = todo.pop()!
    const ax = p[a * 2]
    const ay = p[a * 2 + 1]
    const dx = p[b * 2] - ax
    const dy = p[b * 2 + 1] - ay
    const l2 = dx * dx + dy * dy
    let far = 0
    let at = -1
    for (let i = a + 1; i < b; i++) {
      const px = p[i * 2] - ax
      const py = p[i * 2 + 1] - ay
      const k = l2 ? Math.min(1, Math.max(0, (px * dx + py * dy) / l2)) : 0
      const d = Math.hypot(px - k * dx, py - k * dy)
      if (d > far) {
        far = d
        at = i
      }
    }
    if (far > eps) {
      keep[at] = 1
      todo.push([a, at], [at, b])
    }
  }
  return p.filter((_, i) => keep[i >> 1])
}

/** Whole-number points, simplified just enough to fit the size limit. */
export function encode(strokes: Stroke[], maxBytes = MAX_BYTES): { strokes: Stroke[] } {
  let out: Stroke[] = []
  for (let eps = 1.2; eps < 400; eps *= 1.6) {
    out = strokes.map((s) => ({ ...s, p: simplify(s.p, eps).map((v) => Math.round(Math.min(1000, Math.max(0, v)))) }))
    if (JSON.stringify(out).length <= maxBytes) return { strokes: out }
  }
  // Thousands of dots: keep the first ones that fit.
  while (JSON.stringify(out).length > maxBytes) out = out.slice(0, Math.floor(out.length * 0.9))
  return { strokes: out }
}

/** Curves through the midpoints, so fast strokes stay round. */
export function paint(ctx: CanvasRenderingContext2D, s: Stroke, size: number) {
  const k = size / 1000
  const { p } = s
  ctx.strokeStyle = ctx.fillStyle = s.c
  ctx.lineWidth = s.w * k
  ctx.lineCap = ctx.lineJoin = 'round'
  if (p.length <= 2) {
    ctx.beginPath()
    ctx.arc(p[0] * k, p[1] * k, (s.w * k) / 2, 0, Math.PI * 2)
    ctx.fill()
    return
  }
  ctx.beginPath()
  ctx.moveTo(p[0] * k, p[1] * k)
  for (let i = 2; i < p.length - 2; i += 2)
    ctx.quadraticCurveTo(p[i] * k, p[i + 1] * k, ((p[i] + p[i + 2]) / 2) * k, ((p[i + 1] + p[i + 3]) / 2) * k)
  ctx.lineTo(p[p.length - 2] * k, p[p.length - 1] * k)
  ctx.stroke()
}
