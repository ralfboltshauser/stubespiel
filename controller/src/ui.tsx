import { useConnection } from './store'
import { useCopy } from './Language'
import { type CSSProperties, type ReactNode, useEffect, useRef, useState } from 'react'

const isHex = (c: unknown): c is string => typeof c === 'string' && /^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(c)

/** Dark or light text, whichever reads better on this colour. */
export function textOn(hex: string): string {
  const [r, g, b] = [1, 3, 5].map((i) => {
    const v = parseInt(hex.slice(i, i + 2), 16) / 255
    return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4
  })
  const l = 0.2126 * r + 0.7152 * g + 0.0722 * b
  // Large bold labels: prefer white until it drops below 3:1.
  return 1.05 / (l + 0.05) >= 3 ? '#ffffff' : '#1d2433'
}

export function accentStyle(...candidates: unknown[]): CSSProperties {
  const accent = candidates.find(isHex) ?? '#f0663f'
  return { '--accent': accent, '--on-accent': textOn(accent) } as CSSProperties
}

export function Prompt({ children }: { children: ReactNode }) {
  const long = typeof children === 'string' && children.length > 70
  return <h1 className={long ? 'prompt long' : 'prompt'}>{children}</h1>
}

export function Sent({ emoji = '✓', text }: { emoji?: string; text?: string }) {
  const { t } = useCopy()
  const { pendingView } = useConnection()
  if (pendingView != null) return <div className="center" role="status">
    <div className="dots" aria-hidden="true"><i /><i /><i /></div>
    <h1 className="prompt">{t('sendingToTV')}</h1>
  </div>
  return (
    <div className="center pop" role="status">
      <div className="tick">{emoji}</div>
      <h1 className="prompt">{text ?? t('sent')}</h1>
      <p className="sub">{t('watch')}</p>
    </div>
  )
}

/** Latest value for handlers registered once. */
export function useLatest<T>(value: T) {
  const ref = useRef(value)
  ref.current = value
  return ref
}

export function useInterval(fn: () => void, ms: number) {
  const latest = useLatest(fn)
  useEffect(() => {
    const id = setInterval(() => latest.current(), ms)
    return () => clearInterval(id)
  }, [ms])
}

/** No page scroll, pinch or iOS magnifier inside this element. */
export function useTouchSurface<T extends HTMLElement | SVGElement>() {
  const ref = useRef<T>(null)
  useEffect(() => {
    const el = ref.current
    if (!el) return
    const stop = (e: Event) => e.preventDefault()
    el.addEventListener('touchstart', stop, { passive: false })
    el.addEventListener('touchmove', stop, { passive: false })
    return () => {
      el.removeEventListener('touchstart', stop)
      el.removeEventListener('touchmove', stop)
    }
  }, [])
  return ref
}

/** True for a moment after mounting, so a tap meant for the last screen does nothing. */
export function useSettling(ms = 350) {
  const [settling, set] = useState(true)
  useEffect(() => {
    const id = setTimeout(() => set(false), ms)
    return () => clearTimeout(id)
  }, [ms])
  return settling
}
