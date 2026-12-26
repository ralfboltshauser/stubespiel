import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { Connection } from './connection'
import type { HostMessage } from './protocol'

describe('ordered answer delivery', () => {
  const wire = { readyState: 'open', bufferedAmount: 0, send: vi.fn(), onmessage: (_: { data: string }) => {} }
  const fromTv = (m: HostMessage) => wire.onmessage({ data: JSON.stringify(m) })
  const question = { t: 'view', view: { kind: 'text', prompt: 'Who?', v: 1 } } as const
  let link: Connection
  beforeEach(() => {
    wire.send.mockReset()
    vi.useFakeTimers()
    vi.stubGlobal('window', Object.assign(new EventTarget(), { setInterval }))
    vi.stubGlobal('document', Object.assign(new EventTarget(), { hidden: false }))
    vi.stubGlobal('WebSocket', class { close() {} })
    vi.stubGlobal('RTCPeerConnection', class {
      createDataChannel() { return wire }
      close() {}
    })
    link = new Connection('test-phone')
    link.join('ABCD', { name: 'Alex', avatar: 'kuh' })
    fromTv({ t: 'welcome', pid: 'test-phone', code: 'ABCD', name: 'Alex', seat: 1, color: '#fff' })
    fromTv(question)
  })
  afterEach(() => {
    vi.useRealTimers()
    vi.unstubAllGlobals()
  })
  it('waits for a later pong and retries only the same view with the same nonce', () => {
    link.input(1, 'Sam')
    fromTv({ t: 'pong', at: 0 })
    expect(link.snapshot().pendingView).toBe(1)
    fromTv(question)
    expect(wire.send.mock.calls[2][0]).toBe(wire.send.mock.calls[0][0])
    fromTv({ t: 'pong', at: JSON.parse(wire.send.mock.calls[3][0]).at })
    expect(link.snapshot().pendingView).toBeNull()
    fromTv(question)
    expect(wire.send).toHaveBeenCalledTimes(4)
  })
  it('discards old submissions and never replays lobby commands', () => {
    link.input(1, 'Sam')
    const lobby = { t: 'view', view: { kind: 'lobby', chef: true, v: 2 } } as const
    fromTv(lobby)
    expect(link.snapshot().pendingView).toBeNull()
    wire.send.mockClear()
    link.input(1, 'old')
    link.input(2, { start: 'bluff' })
    fromTv(lobby)
    expect(wire.send).toHaveBeenCalledTimes(1)
  })
  it('keeps the old score out of a new room and suppresses hidden motion', () => {
    fromTv({ t: 'score', points: 42, place: 1 })
    Object.assign(document, { hidden: true })
    link.motion({ x: 1 })
    expect(wire.send).not.toHaveBeenCalled()
    link.join('WXYZ', { name: 'Alex', avatar: 'kuh' })
    expect(link.snapshot().standing).toBeNull()
  })
})
