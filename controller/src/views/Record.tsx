import { useCopy } from '../Language'
import { useEffect, useRef, useState } from 'react'
import { vibrate } from '../fx'
import type { RecordView } from '../net/protocol'
import { connection } from '../store'
import { Prompt, Sent } from '../ui'
import { canRecord, record, type Take } from '../voice'

type Step = 'ready' | 'opening' | 'singing' | 'check' | 'sending' | 'sent'

/** Sing what stands there. Without a microphone the player can pass. */
export function Record({ view, onSend }: { view: RecordView; onSend: (value: unknown) => void }) {
  const { t } = useCopy()
  const [step, setStep] = useState<Step>('ready')
  const [trouble, setTrouble] = useState<'noRecord' | 'louder' | 'micBlocked' | ''>(canRecord() ? '' : 'noRecord')
  const take = useRef<Take | null>(null)
  const clip = useRef<Int16Array | null>(null)
  const button = useRef<HTMLButtonElement>(null)
  const alive = useRef(true)
  useEffect(() => {
    alive.current = true
    return () => {
      alive.current = false
      take.current?.stop()
    }
  }, [])

  const start = async () => {
    setTrouble('')
    setStep('opening')
    try {
      const t = await record(view.seconds ?? 8, (v) => button.current?.style.setProperty('--live', String(v)))
      take.current = t
      if (!alive.current) return t.stop()
      vibrate(40)
      setStep('singing')
      void t.done.catch(() => new Int16Array(0)).then((c) => {
        if (!alive.current) return
        take.current = null
        clip.current = c
        if (c.length < 6000) setTrouble('louder')
        setStep(c.length < 6000 ? 'ready' : 'check')
      })
    } catch {
      if (!alive.current) return
      setTrouble('micBlocked')
      setStep('ready')
    }
  }

  const send = async () => {
    const c = clip.current
    if (!c) return
    setStep('sending')
    const bytes = new Uint8Array(c.buffer, c.byteOffset, c.byteLength)
    // A dropped link comes back by itself, so a few tries are enough.
    for (let i = 0; i < 4 && alive.current; i++) {
      if (await connection.clip(view.v, bytes)) return void (alive.current && setStep('sent'))
      await new Promise((r) => setTimeout(r, 2000))
    }
    if (alive.current) setStep('check')
  }

  if (step === 'sent') return <Sent emoji="🎤" />
  const busy = step === 'opening' || step === 'sending'
  return (
    <div className="fill">
      <Prompt>{step === 'check' ? t('happy') : step === 'singing' ? t('sing') : view.prompt}</Prompt>
      {view.say && (
        <div className="syllables">
          {view.say.split(' ').map((s, i) => (
            <span key={i}>{s}</span>
          ))}
        </div>
      )}
      <p className="sub" role="status">
        {(step === 'ready' && trouble && t(trouble)) || (step === 'singing' ? t('tapDone') : step === 'opening' ? t('opening') : step === 'sending' ? t('sending') : step === 'check' ? '\u00a0' : (view.hint ?? t('tapMic')))}
      </p>
      {step === 'check' || step === 'sending' ? (
        <div className="actions">
          <button className="btn" disabled={busy} onClick={send}>{t('send')}</button>
          <button className="btn quiet" disabled={busy} onClick={() => setStep('ready')}>{t('singAgain')}</button>
        </div>
      ) : (
        <>
          <div className="grow">
            <button
              ref={button}
              className="mic"
              data-on={step === 'singing' || undefined}
              disabled={busy || !canRecord()}
              aria-label={step === 'singing' ? t('done') : t('record')}
              onClick={() => (step === 'singing' ? take.current?.stop() : void start())}
            >
              <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" aria-hidden="true">
                <rect x="8.5" y="2.5" width="7" height="12" rx="3.5" fill="currentColor" />
                <path d="M5 11.5a7 7 0 0 0 14 0M12 18.5v3" />
              </svg>
            </button>
          </div>
          {step === 'ready' && (
            <div className="actions">
              <button className="btn quiet" onClick={() => connection.tap(view.v, 'again')}>{t('listen')}</button>
              <button className="link" onClick={() => onSend('skip')}>{t('skipSong')}</button>
            </div>
          )}
        </>
      )}
    </div>
  )
}
