import type { SkateReceipt } from '../net/protocol'
import { clamp } from './gestures'

const SAMPLE_MS = 250
const RECEIPT_MS = 500

/** The fast channel can drop a packet, and the reliable reply can arrive late.
 * Measure both ages on this phone's clock. Never infer a reply from a send. */
export class SkateSignal {
  private receipt?: SkateReceipt

  constructor(readonly v: number, readonly touch: boolean, private readonly start: number) {}

  packet(now: number, sampleAt: number, x: number) {
    if (!this.touch && now - sampleAt >= SAMPLE_MS) return null
    return { v: this.v, stamp: Math.floor(this.touch ? now : sampleAt), x, e: 0, touch: this.touch ? 1 : 0 }
  }

  local(x: number) {
    return this.touch ? x : clamp(x * 30 / 18, -1, 1)
  }

  confirm(fx: SkateReceipt, now: number) {
    if (fx.v !== this.v || !Number.isFinite(fx.stamp) || !Number.isFinite(fx.x)) return
    if (fx.stamp < this.start || fx.stamp > now || now - fx.stamp >= RECEIPT_MS) return
    if (this.receipt && fx.stamp <= this.receipt.stamp) return
    this.receipt = fx
  }

  status(now: number, local: boolean) {
    const ack = this.receipt
    const tv = ack && now - ack.stamp < RECEIPT_MS ? ack : undefined
    return {
      sensor: local ? 'live' : now - this.start < SAMPLE_MS ? 'waiting' : 'missing',
      tv: tv ? 'live' : now - this.start < RECEIPT_MS ? 'waiting' : 'missing',
      x: tv?.x,
      cue: tv?.cue ?? 0,
      left: !!ack?.left,
      right: !!ack?.right,
    } as const
  }
}
