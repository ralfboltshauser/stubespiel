import { useCopy, LanguageSelect } from '../Language'
import { type FormEvent, useEffect, useState } from 'react'
import type { Phase } from '../net/connection'
import type { Profile } from '../net/protocol'
import { AVATARS } from '../store'
import { Pic } from './Pic'

type Props = {
  phase: Phase
  refused: boolean
  initial: Profile
  initialCode: string
  onJoin: (code: string, p: Profile) => void
  onCancel: () => void
}

export function Join({ phase, refused, initial, initialCode, onJoin, onCancel }: Props) {
  const { t } = useCopy()
  const [code, setCode] = useState(initialCode)
  const [slow, setSlow] = useState(false)
  // With the code from the QR link nobody has to see that field.
  const [askCode, setAskCode] = useState(initialCode.length !== 4)
  const [last, setLast] = useState(initial)

  useEffect(() => {
    setSlow(false)
    if (phase === 'notfound') setAskCode(true)
    if (phase !== 'connecting') return
    const id = setTimeout(() => setSlow(true), 9000)
    return () => clearTimeout(id)
  }, [phase])

  if (phase === 'connecting')
    return (
      <div className="center" role="status">
        <div className="candle" aria-hidden="true">🕯️</div>
        <h1 className="prompt">{t('connectingTv')}</h1>
        <p className="sub">{refused ? t('refused') : slow ? t('slow') : t('code', code)}</p>
        {(slow || refused) && <button className="btn quiet" onClick={onCancel}>{t('back')}</button>}
      </div>
    )

  if (phase === 'full' || phase === 'kicked' || phase === 'elsewhere') {
    const [emoji, title, sub, button] = {
      full: ['🛋️', t('full'), t('fullHint'), t('retry')],
      kicked: ['👋', t('kicked'), t('kickedHint'), t('rejoin')],
      elsewhere: ['📱', t('elsewhere'), t('elsewhereHint'), t('playHere')],
    }[phase]
    return (
      <div className="center pop">
        <div className="big-emoji">{emoji}</div>
        <h1 className="prompt">{title}</h1>
        <p className="sub">{sub}</p>
        <button className="btn" onClick={() => onJoin(code, last)}>{button}</button>
      </div>
    )
  }

  return (
    <div className="join">
      <div className="join-header">
        <p className="brand">Stubespiel</p>
        <LanguageSelect />
      </div>
      <ProfileForm
        initial={last}
        button={t('join')}
        ready={code.length === 4}
        onSubmit={(p) => {
          setLast(p)
          onJoin(code, p)
        }}
      >
        {askCode ? (
          <label className="field">
            <span>{t('tvCode')}</span>
            <input
              className="code"
              value={code}
              onChange={(e) => setCode(e.target.value.toUpperCase().replace(/[^A-Z]/g, '').slice(0, 4))}
              placeholder="ABCD"
              autoCapitalize="characters"
              autoComplete="off"
              autoCorrect="off"
              spellCheck={false}
              enterKeyHint="go"
              aria-invalid={phase === 'notfound'}
              aria-describedby="code-help"
            />
            {phase === 'notfound' && (
              <span className="error" id="code-help" role="alert">
                {t('noTv')}
              </span>
            )}
          </label>
        ) : (
          <button type="button" className="link" onClick={() => setAskCode(true)}>
            {t('code', code)} · {t('edit')}
          </button>
        )}
      </ProfileForm>
    </div>
  )
}

type FormProps = {
  initial: Profile
  button: string
  ready?: boolean
  onSubmit: (p: Profile) => void
  children?: React.ReactNode
}

export function ProfileForm({ initial, button, ready = true, onSubmit, children }: FormProps) {
  const { t } = useCopy()
  const [name, setName] = useState(initial.name)
  const [avatar, setAvatar] = useState(initial.avatar)
  const clean = name.trim().slice(0, 16)
  const submit = (e: FormEvent) => {
    e.preventDefault()
    ;(document.activeElement as HTMLElement | null)?.blur()
    if (clean && ready) onSubmit({ name: clean, avatar })
  }
  return (
    <form className="form" onSubmit={submit}>
      <label className="field">
        <span>{t('yourName')}</span>
        <input
          value={name}
          onChange={(e) => setName(e.target.value)}
          maxLength={16}
          autoComplete="given-name"
          autoCorrect="off"
          spellCheck={false}
          enterKeyHint={ready ? 'go' : 'next'}
          placeholder={t('example')}
        />
      </label>
      <fieldset className="field">
        <legend>{t('picture')}</legend>
        <div className="avatars">
          {AVATARS.map((a) => (
            <label key={a}>
              <input type="radio" name="avatar" checked={a === avatar} onChange={() => setAvatar(a)} aria-label={t(a)} />
              <span aria-hidden="true"><Pic e={a} /></span>
            </label>
          ))}
        </div>
      </fieldset>
      {children}
      <button className="btn stick" disabled={!clean || !ready}>{button}</button>
    </form>
  )
}
