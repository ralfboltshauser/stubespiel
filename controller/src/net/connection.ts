import type { Fx, HostMessage, Profile, Standing, TvSound, View, Welcome } from './protocol'

/**
 * One phone's link to the TV: PeerJS server for the handshake, then a direct
 * WebRTC link. Every (re)connect is a fresh Attempt with a new signaling id;
 * the host recognises the player by pid and gives the seat and screen back.
 */

/** VITE_SIGNAL_URL points a build at another PeerJS server, e.g. a local one for tests. */
const SERVER = import.meta.env.VITE_SIGNAL_URL || 'wss://0.peerjs.com:443/peerjs?key=peerjs'
const ICE: RTCConfiguration = {
  iceServers: [{ urls: ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302'] }],
}
const CID = 'dc_stube'
/** Our own backup mailbox (api/signal.ts), used when the public server is no help. */
const BACKUP = '/api/signal'
const BACKUP_AFTER_MS = 2500
const NOTFOUND_MS = 9000
/** After a refusal leave the public server alone for a while. */
const AVOID_MS = 5 * 60_000
let avoidUntil = 0
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms))
const HEARTBEAT_MS = 5000
const PING_MS = 2000
/** No word from the TV for this long means the link is dead. */
const DEAD_MS = 7000
/** After waking up we want to know quickly. */
const PROBE_MS = 3500
const ATTEMPT_MS = 18000
const BACKOFF_MS = [300, 1500, 3000, 6000, 10000]
/**
 * The public server blocks an IP address for an hour after too many sockets, and
 * a whole living room shares one. So when it refuses, ask rarely.
 */
const REFUSED_MS = [4000, 10000, 20000, 40000, 60000]

export type Phase =
  | 'idle' // join screen
  | 'connecting' // first contact, nothing to show yet
  | 'online'
  | 'reconnecting' // had a seat, getting it back
  | 'notfound' // no TV with this code
  | 'full'
  | 'kicked'
  | 'elsewhere' // another tab of this phone took over

export type Snapshot = {
  phase: Phase
  code: string
  me: Welcome | null
  view: View | null
  /** volumes of the TV; null while unknown */
  sound: TvSound | null
  standing: Standing | null
  pendingView: number | null
  /** the handshake server does not let us in (overloaded, blocked, or no internet) */
  refused: boolean
  /** ms timestamp when the link was lost, for "taking a while" hints */
  lostAt: number
}

const rand = () => Math.random().toString(36).slice(2, 12)

class Attempt {
  readonly pc = new RTCPeerConnection(ICE)
  readonly game: RTCDataChannel
  readonly fast: RTCDataChannel
  private ws: WebSocket | null = null
  private readonly id = `phone-${rand()}`
  private offered: Promise<void> | null = null
  private backupOn = false
  private beat = 0
  private done = false
  private early: RTCIceCandidateInit[] = []

  constructor(
    code: string,
    private on: {
      open: () => void
      message: (m: HostMessage) => void
      doubt: () => void
      lost: (why: string, refused?: boolean) => void
      notfound: () => void
    },
  ) {
    const host = `stubespiel-${code.toLowerCase()}`
    this.game = this.pc.createDataChannel('game', { negotiated: true, id: 1 })
    this.fast = this.pc.createDataChannel('fast', { negotiated: true, id: 2, ordered: false, maxRetransmits: 0 })

    this.pc.onicecandidate = (e) => {
      // An empty candidate marks the end of a generation; the host cannot parse it.
      if (e.candidate?.candidate)
        this.signal({ type: 'CANDIDATE', dst: host, payload: { candidate: e.candidate.toJSON(), type: 'data', connectionId: CID } })
    }
    this.pc.onconnectionstatechange = () => {
      const s = this.pc.connectionState
      if (s === 'failed' || s === 'closed') this.lose(`pc ${s}`)
      else if (s === 'disconnected') this.on.doubt()
    }
    this.game.onopen = () => {
      if (this.done) return
      this.on.open()
      // The handshake server has done its job; late ICE candidates get a moment.
      setTimeout(() => this.closeSignaling(), 8000)
    }
    this.game.onclose = () => this.lose('channel closed')
    this.game.onmessage = (e) => {
      if (this.done) return
      let m: HostMessage
      try {
        m = JSON.parse(typeof e.data === 'string' ? e.data : new TextDecoder().decode(e.data))
      } catch {
        return
      }
      this.on.message(m)
    }

    if (Date.now() < avoidUntil) {
      void this.backup(host)
      return
    }
    const ws = (this.ws = new WebSocket(`${SERVER}&id=${this.id}&token=${rand()}&version=1.5.5`))
    ws.onmessage = (e) => void this.onSignal(e.data, host).catch(() => this.lose('handshake failed'))
    let opened = false
    ws.onopen = () => void (opened = true)
    ws.onclose = () => {
      clearInterval(this.beat)
      if (!opened) avoidUntil = Date.now() + AVOID_MS
      void this.backup(host)
    }
    setTimeout(() => void this.backup(host), BACKUP_AFTER_MS)
    this.beat = window.setInterval(() => this.signal({ type: 'HEARTBEAT' }), HEARTBEAT_MS)
  }

  private signal(m: unknown) {
    if (this.ws?.readyState === WebSocket.OPEN) this.ws.send(JSON.stringify(m))
  }

  private offer() {
    this.offered ??= this.pc.createOffer().then((o) => this.pc.setLocalDescription(o))
    return this.offered
  }

  /** Same offer over our own mailbox, with all candidates in one message. */
  private async backup(host: string) {
    if (this.backupOn || this.done || this.pc.remoteDescription) return
    this.backupOn = true
    try {
      await this.offer()
      for (let i = 0; i < 15 && this.pc.iceGatheringState !== 'complete'; i++) await sleep(100)
      const start = Date.now()
      const post = await fetch(BACKUP, {
        method: 'POST',
        body: JSON.stringify({ box: host, id: rand(), src: this.id, sdp: this.pc.localDescription!.sdp }),
      })
      if (!post.ok) throw new Error(`backup ${post.status}`)
      while (!this.done && !this.pc.remoteDescription) {
        if (Date.now() - start > NOTFOUND_MS) {
          this.done = true
          return this.on.notfound()
        }
        await sleep(700)
        const r = await fetch(`${BACKUP}?box=${this.id}`, { cache: 'no-store' })
        if (!r.ok) throw new Error(`backup ${r.status}`)
        const m = (await r.json()).messages[0]
        if (m && !this.done) await this.answer(m.sdp, m.candidates)
      }
    } catch (e) {
      const ws = this.ws?.readyState
      if (ws !== WebSocket.OPEN && this.game.readyState !== 'open') this.lose(String(e), true)
    }
  }

  private async answer(sdp: string, candidates: RTCIceCandidateInit[] = []) {
    if (this.pc.signalingState !== 'have-local-offer') return // the other route was faster
    await this.pc.setRemoteDescription({ type: 'answer', sdp })
    for (const c of [...this.early.splice(0), ...candidates]) await this.pc.addIceCandidate(c).catch(() => {})
  }

  private async onSignal(raw: string, host: string) {
    if (this.done) return
    const m = JSON.parse(raw)
    if (m.type === 'OPEN') {
      await this.offer()
      const o = this.pc.localDescription!
      this.signal({
        type: 'OFFER',
        dst: host,
        payload: {
          sdp: { type: o.type, sdp: o.sdp },
          type: 'data',
          connectionId: CID,
          label: CID,
          reliable: true,
          serialization: 'raw',
          browser: 'chrome',
        },
      })
    } else if (m.type === 'ANSWER' && m.payload?.sdp) {
      await this.answer(m.payload.sdp.sdp)
    } else if (m.type === 'CANDIDATE' && m.payload?.candidate) {
      // The host's candidates can overtake its answer. A single odd one is harmless.
      if (this.pc.remoteDescription) await this.pc.addIceCandidate(m.payload.candidate).catch(() => {})
      else this.early.push(m.payload.candidate)
    } else if (m.type === 'EXPIRE' && this.game.readyState !== 'open' && !this.pc.remoteDescription) {
      void this.backup(host) // the TV itself may only be reachable there
    } else if (m.type === 'ERROR' || m.type === 'ID-TAKEN') {
      void this.backup(host)
    }
  }

  private lose(why: string, refused = false) {
    if (this.done) return
    this.done = true
    this.on.lost(why, refused)
  }

  private closeSignaling() {
    clearInterval(this.beat)
    if (!this.ws) return
    this.ws.onclose = null
    this.ws.close()
  }

  close() {
    this.done = true
    this.closeSignaling()
    this.pc.close()
  }
}

export class Connection {
  private snap: Snapshot = { phase: 'idle', pendingView: null, code: '', me: null, view: null, sound: null, standing: null, refused: false, lostAt: 0 }
  private listeners = new Set<() => void>()
  private fxListeners = new Set<(fx: Fx) => void>()
  private attempt: Attempt | null = null
  private attemptAt = 0
  private tries = 0
  private retryTimer = 0
  private lastHeard = 0
  private lastTick = 0
  private lastPing = 0
  private probeAt = 0
  private seated = false
  private profile: Profile = { name: '', avatar: '' }
  /** Last answer until the TV has provably received it (a pong sent after it). */
  private unacked: { v: number; value: unknown; n: string; at: number } | null = null
  private clock = 0
  private tabs: BroadcastChannel | null = null
  private tabId = rand()

  constructor(private pid: string) {
    window.setInterval(() => this.tick(), 500)
    document.addEventListener('visibilitychange', () => document.visibilityState === 'visible' && this.wake())
    window.addEventListener('pageshow', (e) => e.persisted && this.wake())
    window.addEventListener('online', () => this.wake())
    window.addEventListener('pagehide', () => {
      // Tell the TV at once instead of letting it time out.
      this.stop()
      if (this.snap.phase === 'online') this.set({ phase: 'reconnecting', lostAt: Date.now() })
    })
    if ('BroadcastChannel' in window) {
      this.tabs = new BroadcastChannel('stubespiel')
      this.tabs.onmessage = (e) => {
        if (e.data?.claim && e.data.claim !== this.tabId && this.active()) {
          this.stop()
          this.set({ phase: 'elsewhere' })
        }
      }
    }
  }

  subscribe = (fn: () => void) => {
    this.listeners.add(fn)
    return () => void this.listeners.delete(fn)
  }
  snapshot = () => this.snap
  onFx(fn: (fx: Fx) => void) {
    this.fxListeners.add(fn)
    return () => void this.fxListeners.delete(fn)
  }

  join(code: string, profile: Profile) {
    this.stop()
    this.profile = profile
    this.tries = 0
    this.unacked = null
    this.tabs?.postMessage({ claim: this.tabId })
    this.set({ phase: 'connecting', code: code.toUpperCase(), me: null, view: null, sound: null, standing: null, pendingView: null, refused: false, lostAt: Date.now() })
    this.connect()
  }

  /** Back to the join screen. */
  leave() {
    this.stop()
    this.unacked = null
    this.set({ phase: 'idle', me: null, view: null, pendingView: null, standing: null, sound: null })
  }

  rename(profile: Profile) {
    this.profile = profile
    this.send({ t: 'rename', ...profile })
    if (this.snap.me) this.set({ me: { ...this.snap.me, name: profile.name } })
  }

  /** Turns the TV up or down. */
  volume(sound: TvSound) {
    this.set({ sound })
    this.send({ t: 'sound', ...sound })
  }

  /** An emoji that flies over the TV. */
  cheer(e: string) {
    this.send({ t: 'react', e })
  }

  /** The answer to the current view. Survives a dropped link: it is sent again. */
  input(v: number, value: unknown, n = rand()) {
    // Stale lobby commands must never start a game after a reconnect.
    const view = this.snap.view
    if (!view || view.v !== v) return
    if (view.kind === 'lobby') {
      this.send({ t: 'input', v, value, n })
      return
    }
    this.unacked = { v, value, n, at: ++this.clock }
    this.set({ pendingView: v })
    this.send({ t: 'input', v, value, n })
    this.ping()
  }

  /** Momentary button (boost): pointless to repeat later. */
  tap(v: number, value: unknown) {
    this.send({ t: 'input', v, value })
  }

  motion(data: Record<string, number>) {
    if (!this.seated || document.hidden) return
    const ch = this.attempt?.fast
    // Skip samples rather than queue them on a slow link.
    if (ch?.readyState === 'open' && ch.bufferedAmount < 2000) ch.send(JSON.stringify({ t: 'motion', ...data }))
  }

  /** A recording in small pieces. False if the link broke on the way. */
  async clip(v: number, pcm: Uint8Array): Promise<boolean> {
    const link = this.attempt
    const size = 9000 // divisible by 3, so the pieces join without padding
    const n = Math.ceil(pcm.length / size)
    for (let i = 0; i < n; i++) {
      while (this.attempt === link && link && link.game.bufferedAmount > 60_000) await sleep(15)
      if (!link || this.attempt !== link || !this.seated || link.game.readyState !== 'open') return false
      this.send({ t: 'clip', v, i, n, d: btoa(String.fromCharCode(...pcm.subarray(i * size, (i + 1) * size))) })
    }
    return true
  }

  private active() {
    return ['connecting', 'online', 'reconnecting'].includes(this.snap.phase)
  }

  private set(patch: Partial<Snapshot>) {
    this.snap = { ...this.snap, ...patch }
    this.listeners.forEach((fn) => fn())
  }

  private send(m: unknown) {
    const ch = this.attempt?.game
    if (this.seated && ch?.readyState === 'open') ch.send(JSON.stringify(m))
  }

  private ping() {
    this.send({ t: 'ping', at: ++this.clock })
  }

  private stop() {
    clearTimeout(this.retryTimer)
    this.retryTimer = 0
    this.attempt?.close()
    this.attempt = null
    this.seated = false
    this.probeAt = 0
  }

  private connect() {
    this.stop()
    this.attemptAt = Date.now()
    const code = this.snap.code
    // Handlers of an abandoned attempt must not touch the current one.
    let self: Attempt | null = null
    const mine = <A extends unknown[]>(fn: (...a: A) => void) => (...a: A) => {
      if (self && this.attempt === self) fn(...a)
    }
    try {
      self = new Attempt(code, {
        open: mine(() => this.attempt!.game.send(JSON.stringify({ t: 'hello', pid: this.pid, ...this.profile }))),
        message: mine((m: HostMessage) => this.receive(m)),
        doubt: mine(() => this.probe()),
        lost: mine((why: string, refused?: boolean) => this.lost(why, refused)),
        notfound: mine(() => this.notfound()),
      })
      this.attempt = self
    } catch (e) {
      this.lost(String(e))
    }
  }

  private notfound() {
    // Someone who was already playing keeps trying: the TV may be back shortly.
    if (this.snap.me) return this.lost('host not found')
    this.stop()
    this.set({ phase: 'notfound' })
  }

  private lost(why: string, refused = false) {
    console.info('[stubespiel] link lost:', why)
    this.stop()
    if (!this.active()) return
    if (this.snap.phase === 'online') this.set({ phase: 'reconnecting', lostAt: Date.now() })
    if (refused !== this.snap.refused) this.set({ refused })
    // A hidden page is asleep; wake() reconnects.
    if (document.visibilityState === 'hidden') return
    const steps = refused ? REFUSED_MS : BACKOFF_MS
    const wait = steps[Math.min(this.tries++, steps.length - 1)]
    this.retryTimer = window.setTimeout(() => this.connect(), wait * (0.8 + Math.random() * 0.4))
  }

  private wake() {
    if (!this.active()) return
    this.lastTick = Date.now()
    if (this.seated) return this.probe()
    if (!this.snap.refused) this.tries = 0
    // Leave an attempt that only just started alone.
    if (Date.now() - this.attemptAt > (this.attempt || this.snap.refused ? 4000 : 0)) this.connect()
  }

  /** Is the TV still there? Answer needed within PROBE_MS. */
  private probe() {
    if (!this.seated || this.probeAt) return
    this.probeAt = Date.now()
    this.ping()
  }

  private tick() {
    const now = Date.now()
    const slept = now - this.lastTick > 3000
    this.lastTick = now
    if (!this.active() || document.visibilityState === 'hidden') return
    if (!this.seated) {
      if (this.attempt && now - this.attemptAt > ATTEMPT_MS) this.lost('attempt timed out')
      else if (!this.attempt && !this.retryTimer) this.connect()
      return
    }
    if (slept) {
      this.probe()
      return
    }
    if (this.probeAt && now - this.probeAt > PROBE_MS) return this.lost('no answer after waking up')
    if (now - this.lastHeard > DEAD_MS) return this.lost('no answer')
    if (now - this.lastPing > PING_MS) {
      this.lastPing = now
      this.ping()
    }
  }

  private receive(m: HostMessage) {
    this.lastHeard = Date.now()
    this.probeAt = 0
    switch (m.t) {
      case 'welcome':
        this.seated = true
        this.tries = 0
        this.set({ phase: 'online', me: m, refused: false })
        break
      case 'language':
        if (this.snap.me) this.set({ me: { ...this.snap.me, lang: m.lang } })
        break
      case 'view': {
        const open = this.unacked
        if (open && open.v !== m.view.v) this.unacked = null
        // The link broke right after answering: the TV still shows the question.
        else if (open) this.input(open.v, open.value, open.n)
        this.set({ view: m.view, pendingView: this.unacked?.v ?? null })
        break
      }
      case 'sound':
        this.set({ sound: { music: m.music, fx: m.fx } })
        break
      case 'score':
        this.set({ standing: { points: m.points, place: m.place } })
        break
      case 'fx':
        this.fxListeners.forEach((fn) => fn(m))
        break
      case 'pong':
        if (this.unacked && m.at > this.unacked.at) {
          this.unacked = null
          this.set({ pendingView: null })
        }
        break
      case 'full':
      case 'kicked':
        this.stop()
        this.set({ phase: m.t, view: null, me: null })
        break
    }
  }
}
