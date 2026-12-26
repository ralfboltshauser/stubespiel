import { useCopy } from '../Language'
import { useEffect, useRef, useState } from 'react'
import type { NumberView } from '../net/protocol'
import { Prompt, Sent, useLatest } from '../ui'

type Props = { view: NumberView; onSend: (n: number) => void }

export function NumberInput({ view, onSend }: Props) {
  const { show } = useCopy()
  const [sent, setSent] = useState<number | null>(null)
  const send = (n: number) => {
    setSent(n)
    onSend(n)
  }
  if (sent != null) return <Sent text={`${show(sent)}${view.unit ? ` ${view.unit}` : ''}`} />
  const { min, max } = view
  const step = view.step && view.step > 0 ? view.step : 1
  const small = min != null && max != null && (max - min) / step <= 100
  return small ? <Dial view={view} min={min} max={max} step={step} onSend={send} /> : <Keypad view={view} step={step} onSend={send} />
}

/** Small range: plus, minus and a slider. */
function Dial({ view, min, max, step, onSend }: Props & { min: number; max: number; step: number }) {
  const { show, t } = useCopy()
  const snap = (v: number) => Number(Math.min(max, Math.max(min, min + Math.round((v - min) / step) * step)).toFixed(6))
  const [value, setValue] = useState(() => snap((min + max) / 2))
  const timer = useRef(0)
  const stop = () => clearTimeout(timer.current)
  useEffect(() => stop, [])
  // Holding the button counts on, a little faster over time.
  const hold = (dir: number) => {
    const go = (wait: number) => {
      setValue((v) => snap(v + dir * step))
      timer.current = window.setTimeout(() => go(Math.max(60, wait * 0.8)), wait)
    }
    stop()
    go(420)
  }
  const button = (dir: number, label: string, sign: string) => (
    <button
      type="button"
      className="round"
      aria-label={label}
      onPointerDown={() => hold(dir)}
      onPointerUp={stop}
      onPointerLeave={stop}
      onPointerCancel={stop}
      // Keyboard and screen reader presses come without a pointer.
      onClick={(e) => e.detail === 0 && setValue((v) => snap(v + dir * step))}
    >
      {sign}
    </button>
  )
  return (
    <div className="fill pop">
      <Prompt>{view.prompt}</Prompt>
      <div className="dial">
        <output className="number">
          {show(value)}
          {view.unit && <small> {view.unit}</small>}
        </output>
        <div className="dial-row">
          {button(-1, t('less'), '−')}
          <input
            type="range"
            min={min}
            max={max}
            step={step}
            value={value}
            onChange={(e) => setValue(snap(Number(e.target.value)))}
            aria-label={view.prompt}
            style={{ '--at': `${((value - min) / (max - min || 1)) * 100}%` } as React.CSSProperties}
          />
          {button(1, t('more'), '+')}
        </div>
        <div className="dial-ends"><span>{show(min)}</span><span>{show(max)}</span></div>
      </div>
      <button className="btn" onClick={() => onSend(value)}>{t('send')}</button>
    </div>
  )
}

/** Any number: own keypad, so no keyboard slides over the question. */
function Keypad({ view, step, onSend }: Props & { step: number }) {
  const { show, decimal, t } = useCopy()
  const [text, setText] = useState('')
  const { min, max, unit } = view
  const decimals = step % 1 !== 0
  const negative = min != null && min < 0
  const value = Number(text)
  const filled = /\d/.test(text)
  const problem = !filled ? '' : min != null && value < min ? t('min', show(min)) : max != null && value > max ? t('max', show(max)) : ''

  const press = (k: string) =>
    setText((t) => {
      if (k === '⌫') return t.slice(0, -1)
      if (k === '±') return t.startsWith('-') ? t.slice(1) : `-${t}`
      if (k === '.') return t.includes('.') ? t : `${/\d/.test(t) ? t : `${t}0`}.`
      const digits = t.replace(/\D/g, '')
      return digits.length >= 12 ? t : t === '0' || t === '-0' ? t.slice(0, -1) + k : t + k
    })
  const submit = () => filled && !problem && onSend(value)
  const keys = useLatest((e: KeyboardEvent) => {
    if (/^\d$/.test(e.key)) press(e.key)
    else if (e.key === 'Backspace') press('⌫')
    else if ((e.key === ',' || e.key === '.') && decimals) press('.')
    else if (e.key === '-' && negative) press('±')
    else if (e.key === 'Enter' && !(e.target instanceof HTMLButtonElement)) submit()
  })
  useEffect(() => {
    const on = (e: KeyboardEvent) => keys.current(e)
    window.addEventListener('keydown', on)
    return () => window.removeEventListener('keydown', on)
  }, [])

  const [whole, part] = text.split('.')
  const digits = whole.replace('-', '')
  const shown = `${whole.startsWith('-') ? '−' : ''}${digits ? show(Number(digits)) : ''}${part != null ? `${decimal}${part}` : ''}`
  const extra = [decimals && '.', negative && '±'].filter(Boolean) as string[]
  return (
    <div className="fill pop">
      <Prompt>{view.prompt}</Prompt>
      <div className="entry">
        <output className="number" data-empty={!text || undefined}>
          {shown || '?'}
          {unit && <small> {unit}</small>}
        </output>
        <p className="error" role="status">{problem || '\u00a0'}</p>
      </div>
      <div className="keypad">
        {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((k) => (
          <button key={k} type="button" onClick={() => press(k)}>{k}</button>
        ))}
        <span className="split">
          {extra.map((k) => (
            <button key={k} type="button" onClick={() => press(k)} aria-label={k === '.' ? t('decimal') : t('sign')}>{k === '.' ? decimal : k}</button>
          ))}
        </span>
        <button type="button" onClick={() => press('0')}>0</button>
        <button type="button" className="erase" onClick={() => press('⌫')} aria-label={t('delete')} disabled={!text}>
          <svg viewBox="0 0 24 24" width="30" height="30" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="M9 5h11a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H9l-6-7zM12 9.5l5 5M17 9.5l-5 5" /></svg>
        </button>
      </div>
      <button className="btn" disabled={!filled || !!problem} onClick={submit}>{t('send')}</button>
    </div>
  )
}
