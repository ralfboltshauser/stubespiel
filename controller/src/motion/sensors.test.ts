import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { trayTilt, type Sample } from './gestures'

describe('phone motion events', () => {
  beforeEach(() => {
    vi.resetModules()
    vi.useFakeTimers()
    vi.stubGlobal('window', Object.assign(new EventTarget(), { isSecureContext: true }))
    vi.stubGlobal('DeviceMotionEvent', {})
    vi.stubGlobal('screen', { orientation: { angle: 0 } })
  })

  afterEach(() => {
    vi.useRealTimers()
    vi.unstubAllGlobals()
  })

  function move(x: number, z: number) {
    window.dispatchEvent(Object.assign(new Event('devicemotion'), {
      accelerationIncludingGravity: { x, y: 0, z },
      acceleration: { x: 0, y: 0, z: 0 },
    }))
  }

  it.each(['Android', 'iPhone'])('reports the lower edge with the %s acceleration convention', async (userAgent) => {
    vi.stubGlobal('navigator', { userAgent })
    const ios = userAgent === 'iPhone'
    if (ios) vi.stubGlobal('DeviceMotionEvent', { requestPermission: async () => 'granted' })
    const sensors = await import('./sensors')
    const heard: Sample[] = []
    const off = sensors.onSample((s) => heard.push(s))
    sensors.initSensors()
    if (ios) await sensors.askForMotion()
    move(0, 0)
    move(NaN, 9)
    expect(heard).toHaveLength(0)
    const sign = ios ? -1 : 1
    move(-3 * sign, 9.34 * sign)
    expect(trayTilt(heard[0], sensors.pageAngle()).x).toBeGreaterThan(0.5)
    for (let i = 0; i < 18; i++) {
      vi.advanceTimersByTime(16)
      move(3 * sign, 9.34 * sign)
    }
    expect(trayTilt(heard.at(-1)!).x).toBeLessThan(-0.5)
    off()
    move(0, sign * 9.81)
    expect(heard).toHaveLength(19)
  })

  it('releases idle sensors and pauses a live controller while hidden or on touch', async () => {
    vi.stubGlobal('navigator', { userAgent: 'Android' })
    vi.stubGlobal('document', Object.assign(new EventTarget(), { hidden: false }))
    const remove = vi.spyOn(window, 'removeEventListener')
    const sensors = await import('./sensors')
    sensors.initSensors()
    move(0, 9)
    vi.advanceTimersByTime(2100)
    expect(remove).toHaveBeenCalledWith('devicemotion', expect.any(Function))
    const heard = vi.fn()
    const off = sensors.onSample(heard)
    move(1, 9)
    Object.assign(document, { hidden: true })
    document.dispatchEvent(new Event('visibilitychange'))
    move(2, 9)
    Object.assign(document, { hidden: false })
    document.dispatchEvent(new Event('visibilitychange'))
    move(3, 9)
    sensors.preferTouch(true)
    move(4, 9)
    expect(heard).toHaveBeenCalledTimes(2)
    off()
  })

  it('does not start reading when permission is refused', async () => {
    vi.stubGlobal('navigator', { userAgent: 'iPhone' })
    vi.stubGlobal('DeviceMotionEvent', { requestPermission: async () => 'denied' })
    const sensors = await import('./sensors')
    const heard = vi.fn()
    const off = sensors.onSample(heard)
    sensors.initSensors()
    await sensors.askForMotion()
    move(-3, 9)
    expect(heard).not.toHaveBeenCalled()
    off()
  })
})
