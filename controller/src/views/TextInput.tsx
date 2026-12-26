import { useCopy } from '../Language'
import { type FormEvent, useEffect, useRef, useState } from 'react'
import { paint } from '../draw/strokes'
import type { Stroke, TextView } from '../net/protocol'
import { draft } from '../store'
import { Prompt, Sent } from '../ui'

export function TextInput({ view, draftKey, onSend }: { view: TextView; draftKey: string; onSend: (v: string) => void }) {
  const { t } = useCopy()
  const max = view.max ?? 60
  const [text, setText] = useState(() => draft.get<string>(draftKey) ?? '')
  const [sent, setSent] = useState(false)
  if (sent) return <Sent />
  const submit = (e?: FormEvent) => {
    e?.preventDefault()
    const clean = text.trim()
    if (!clean) return
    ;(document.activeElement as HTMLElement | null)?.blur()
    setSent(true)
    onSend(clean)
  }
  const change = (raw: string) => {
    const v = raw.replace(/\n/g, ' ').slice(0, max)
    setText(v)
    draft.set(draftKey, v)
  }
  const left = max - text.length
  return (
    <form className="top pop" onSubmit={submit}>
      <Prompt>{view.prompt}</Prompt>
      {view.drawing && <Drawing strokes={view.drawing.strokes} />}
      <div className="field">
        <textarea
          value={text}
          onChange={(e) => change(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && !e.nativeEvent.isComposing && (e.preventDefault(), submit())}
          rows={max > 30 ? 2 : 1}
          maxLength={max}
          placeholder={view.placeholder ?? t('write')}
          aria-label={view.prompt}
          enterKeyHint="send"
          autoComplete="off"
        />
        {left <= 15 && <span className="count" aria-live="polite">{t('left', left)}</span>}
      </div>
      <button className="btn" disabled={!text.trim()}>{view.button ?? t('send')}</button>
    </form>
  )
}

/** The drawing to describe. It shrinks with the open keyboard so it stays in sight. */
function Drawing({ strokes }: { strokes: Stroke[] }) {
  const { t } = useCopy()
  const ref = useRef<HTMLCanvasElement>(null)
  const [side, setSide] = useState(280)
  useEffect(() => {
    const vv = window.visualViewport
    const fit = () => {
      const h = vv?.height ?? window.innerHeight
      setSide(Math.round(Math.max(140, Math.min(window.innerWidth - 48, h * (h < 560 ? 0.33 : 0.42), 420))))
    }
    fit()
    vv?.addEventListener('resize', fit)
    window.addEventListener('resize', fit)
    return () => {
      vv?.removeEventListener('resize', fit)
      window.removeEventListener('resize', fit)
    }
  }, [])
  useEffect(() => {
    const c = ref.current!
    const px = Math.round(side * Math.min(3, window.devicePixelRatio || 1))
    c.width = c.height = px
    const ctx = c.getContext('2d')!
    for (const s of strokes) paint(ctx, s, px)
  }, [strokes, side])
  return <canvas ref={ref} className="shown-drawing" style={{ width: side, height: side }} role="img" aria-label={t('drawing')} />
}
