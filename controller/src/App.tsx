import { useCopy } from './Language'
import { Pic } from './views/Pic'
import { useEffect, useRef, useState } from 'react'
import { keepAwake, runFx, playSound, vibrate } from './fx'
import type { Profile, View } from './net/protocol'
import { connection, loadProfile, saveProfile, seatedCode, useConnection } from './store'
import { accentStyle } from './ui'
import { holdPage } from './phone'
import { Cheer } from './views/Cheer'
import { Choice } from './views/Choice'
import { Draw } from './views/Draw'
import { FullButton } from './views/Full'
import { Join, ProfileForm } from './views/Join'
import { Lobby } from './views/Lobby'
import { Motion } from './views/Motion'
import { NumberInput } from './views/NumberInput'
import { Record } from './views/Record'
import { Result, Score, Wait } from './views/Simple'
import { SoundButton } from './views/Sound'
import { TextInput } from './views/TextInput'

const codeFromUrl = () => (new URLSearchParams(location.search).get('r') ?? '').toUpperCase().replace(/[^A-Z]/g, '').slice(0, 4)

export function App() {
  const { t } = useCopy()
  const { phase, code, me, view, lostAt, refused, standing } = useConnection()
  const [profile, setProfile] = useState(loadProfile)
  const [editing, setEditing] = useState(false)
  const veil = useRef<HTMLDivElement>(null)

  const join = (c: string, p: Profile) => {
    setProfile(p)
    saveProfile(p)
    // A reload must find the same table again.
    const url = new URL(location.href)
    url.searchParams.set('r', c)
    history.replaceState(null, '', url)
    connection.join(c, p)
  }

  useEffect(() => {
    const c = codeFromUrl()
    // Scanning is joining. Without a name the TV gives one, and the lobby asks for it.
    if (c.length === 4 && connection.snapshot().phase === 'idle') connection.join(c, profile)
    return connection.onFx((fx) => runFx(fx, veil.current))
  }, [])

  const playing = phase === 'online' || phase === 'reconnecting'
  useEffect(() => {
    if (phase === 'online') seatedCode.set(code)
    if (phase === 'kicked') seatedCode.set('')
  }, [phase, code])
  useEffect(() => (playing ? keepAwake() : undefined), [playing])
  useEffect(() => (playing ? holdPage() : undefined), [playing])
  const swung = view?.kind === 'motion' || view?.kind === 'record'
  useEffect(() => {
    if (swung) dispatchEvent(new Event('stubespiel:motion'))
  }, [swung, view?.v])

  const inLobby = view?.kind === 'lobby'
  useEffect(() => setEditing(inLobby && playing && !profile.name), [inLobby, playing])

  if (!playing) {
    return (
      <div className="app" style={accentStyle()}>
        <main className="stage">
          <Join
            phase={phase}
            refused={refused}
            initial={profile}
            initialCode={code || codeFromUrl()}
            onJoin={join}
            onCancel={() => connection.leave()}
          />
        </main>
      </div>
    )
  }

  const name = me?.name || profile.name
  return (
    <div className="app" style={accentStyle(view?.accent, me?.color)} data-kind={view?.kind} data-mode={view?.kind === 'motion' ? view.mode : undefined}>
      <header className="bar">
        <button
          className="chip"
          style={accentStyle(me?.color)}
          disabled={!inLobby || editing}
          onClick={() => setEditing(true)}
          aria-label={inLobby ? t('editName', name) : name}
        >
          <span aria-hidden="true"><Pic e={profile.avatar} /></span>
          <b>{name}</b>
          {inLobby && !editing && <Pencil />}
        </button>
        <div className="bar-right">
          {standing && standing.place > 0 && <Score standing={standing} />}
          {phase === 'online' && <span className="status" role="status" aria-label={t('connected')} />}
          <SoundButton />
          <FullButton />
        </div>
      </header>
      {phase === 'reconnecting' && <Status since={lostAt} />}
      <main className="stage">
        {editing ? (
          <ProfileForm
            initial={profile}
            button={t('save')}
            onSubmit={(p) => {
              setProfile(p)
              saveProfile(p)
              connection.rename(p)
              setEditing(false)
            }}
          />
        ) : view ? (
          <Screen view={view} code={code} />
        ) : (
          <Wait view={{ v: 0, kind: 'wait', text: t('soon'), emoji: '🕯️' }} />
        )}
      </main>
      {view && !editing && cheers(view) && <Cheer />}
      <div className="veil" ref={veil} />
    </div>
  )
}

/** Whoever has nothing to do may cheer, unless that would give them away. */
const cheers = (view: View) => (view.kind === 'wait' && !view.secret) || view.kind === 'result' || (view.kind === 'lobby' && !view.chef)

/** A new view id means a fresh screen; the same id after a reconnect keeps what was typed or drawn. */
function Screen({ view, code }: { view: View; code: string }) {
  const { t } = useCopy()
  const draftKey = `${code}-${view.v}`
  const send = (value: unknown) => {
    connection.input(view.v, value)
    if (['choice', 'text', 'draw', 'number'].includes(view.kind)) vibrate(22)
  }
  const title = view.title && <h2 className="title">{view.title}</h2>
  const body = () => {
    switch (view.kind) {
      case 'lobby':
        return <Lobby key="lobby" view={view} onStart={(id, extraTime) => {
          playSound('join')
          vibrate(35)
          send({ start: id, extraTime })
        }} onPeek={(id) => send({ peek: id })} onCeremony={() => send({ ceremony: true })} />
      case 'wait':
        return <Wait key="wait" view={view} />
      case 'result':
        return <Result key={view.v} view={view} />
      case 'text':
        return <TextInput key={view.v} view={view} draftKey={draftKey} onSend={send} />
      case 'choice':
        return <Choice key={view.v} view={view} onSend={send} />
      case 'number':
        return <NumberInput key={view.v} view={view} onSend={send} />
      case 'draw':
        return <Draw key={view.v} view={view} draftKey={draftKey} onSend={send} />
      case 'motion':
        return <Motion key={view.v} view={view} onSend={send} />
      case 'record':
        return <Record key={view.v} view={view} onSend={send} />
      default:
        return <Wait key="wait" view={{ v: 0, kind: 'wait', text: t('watch'), emoji: '📺' }} />
    }
  }
  return (
    <>
      {title}
      {body()}
    </>
  )
}

function Status({ since }: { since: number }) {
  const { t } = useCopy()
  const [, tick] = useState(0)
  useEffect(() => {
    const id = setInterval(() => tick((n) => n + 1), 1000)
    return () => clearInterval(id)
  }, [])
  // A short hiccup deserves no words.
  const waited = Date.now() - since
  if (waited < 900) return null
  return (
    <span className="status words" role="status" data-lost>
      <span>{t('reconnect')}</span>
      {waited > 20000 && (
        <button className="link" onClick={() => connection.leave()}>
          {t('newCode')}
        </button>
      )}
    </span>
  )
}

const Pencil = () => (
  <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <path d="M4 20h4L19 9l-4-4L4 16zM13 7l4 4" />
  </svg>
)
