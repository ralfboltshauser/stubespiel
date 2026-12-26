import { getCache } from '@vercel/functions'

/**
 * Backup handshake route for when the public PeerJS server refuses us.
 * A mailbox is a few short-lived cache slots; readers skip ids they know.
 *   POST {box, id, ...}  leave a message    GET ?box=...  read the messages
 */
const SLOTS = 16
const BOX = /^[a-z0-9-]{4,40}$/
const headers = { 'cache-control': 'no-store' }
const json = (body: unknown, status = 200) => Response.json(body, { status, headers })
const key = (box: string, slot: number) => `stube:${box}:${slot}`

export async function GET(req: Request) {
  const box = new URL(req.url).searchParams.get('box') ?? ''
  if (!BOX.test(box)) return json({ error: 'box' }, 400)
  const cache = getCache()
  const all = await Promise.all(Array.from({ length: SLOTS }, (_, i) => cache.get(key(box, i))))
  return json({ messages: all.filter(Boolean) })
}

export async function POST(req: Request) {
  const raw = await req.text()
  if (raw.length > 16_000) return json({ error: 'size' }, 413)
  let m: { box?: unknown; id?: unknown }
  try {
    m = JSON.parse(raw)
  } catch {
    return json({ error: 'json' }, 400)
  }
  if (typeof m?.box !== 'string' || !BOX.test(m.box) || typeof m.id !== 'string') return json({ error: 'box' }, 400)
  await getCache().set(key(m.box, Math.floor(Math.random() * SLOTS)), m, { ttl: 45 })
  return json({ ok: true })
}
