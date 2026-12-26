import { useCopy, LanguageSelect } from '../Language'
import { playSound, vibrate } from '../fx'
import { useEffect, useState } from 'react'
import { askForMotion, useMotionStatus, preferTouch, usePrefersTouch } from '../motion/sensors'
import type { LobbyView } from '../net/protocol'
import { useSettling } from '../ui'

const categories = ['all', 'new', 'party', 'sport'] as const

export function Lobby({ view, onStart, onPeek, onCeremony }: { view: LobbyView; onPeek: (id: string) => void; onStart: (id: string, extraTime?: boolean) => void; onCeremony: () => void }) {
  const { t } = useCopy()
  const motion = useMotionStatus()
  const touch = usePrefersTouch()
  const [category, setCategory] = useState<(typeof categories)[number]>('all')
  const [picked, setPicked] = useState('')
  const [extra, setExtra] = useState(view.extraTime ?? false)
  const [started, setStarted] = useState(false)
  const settling = useSettling()
  const games = view.games ?? []
  const filtered = games.filter((g) => {
    if (category === 'new') return g.new
    if (category === 'party') return g.kind === 'party'
    if (category === 'sport') return g.kind === 'sport'
    return true
  })
  const here = view.here ?? 8
  const missing = (g: { min?: number }) => Math.max(0, (g.min ?? 1) - here)
  const starter = category === 'all' && !games.some((g) => g.played) ? filtered.find((g) => g.id === 'eisstock') : null
  if (starter) filtered.unshift(...filtered.splice(filtered.indexOf(starter), 1))
  const chosen = games.find((g) => g.id === picked)
  const game = chosen && !missing(chosen) ? chosen : undefined
  // The TV lifts the cover of the game under the finger.
  const choose = (id: string) => {
    if (id && id !== picked) {
      playSound('tick')
      vibrate(12)
    }
    setPicked(id)
    onPeek(id)
  }
  const ready = picked === '?' || !!game

  // The host may refuse (too few players); then the button comes back.
  useEffect(() => {
    if (!started) return
    const id = setTimeout(() => setStarted(false), 3000)
    return () => clearTimeout(id)
  }, [started])
  useEffect(() => setExtra(view.extraTime ?? false), [view.extraTime, view.chef])

  if (motion === 'ask' && !touch)
    return (
      <div className="center pop">
        {view.chef && <LanguageSelect room />}
        <div className="big-emoji wiggle">📱</div>
        <h1 className="prompt">{t('askMotion')}</h1>
        <p className="sub">{t('motionHint')}</p>
        <div className="actions">
          <button className="btn" onClick={askForMotion}>{t('enableMotion')}</button>
          <button className="btn quiet" onClick={() => preferTouch(true)}>{t('useTouch')}</button>
        </div>
      </div>
    )

  if (!view.chef || !games.length)
    return (
      <div className="center pop">
        <div className="big-emoji">🎉</div>
        <h1 className="prompt">{t('joined')}</h1>
        <p className="sub">{t('soon')}. {t('watch')}</p>
        {!!view.titles?.length && (
          <div className="titles">
            <h2>{t('titles')}</h2>
            <ul>
              {view.titles.map((t, i) => (
                <li key={i}><span aria-hidden="true">{t.emoji}</span> {t.title}</li>
              ))}
            </ul>
          </div>
        )}
      </div>
    )

  return (
    <div className="fill" inert={settling}>
      <LanguageSelect room />
      {games.some((g) => g.new) ? (
        <div className="game-filters" role="group" aria-label={t('filter')}>
          {categories.map((label) => (
            <button
              key={label}
              aria-pressed={category === label}
              onClick={() => {
                if (category === label) return
                setCategory(label)
                choose('')
              }}
            >
              {t(label)}
            </button>
          ))}
        </div>
      ) : <h1 className="prompt">{t('pickQuestion')}</h1>}
      <div key={category} className="games" role="radiogroup" aria-label={t('games')}>
        {category === 'all' && <button className="game" role="radio" aria-checked={picked === '?'} onClick={() => choose('?')}>
          <span className="game-emoji" aria-hidden="true">🎲</span>
          <span>
            <b>{t('surprise')}</b>
            <small>{t('surpriseHint')}</small>
          </span>
        </button>}
        {filtered.map((g) => (
          <button key={g.id} className="game" role="radio" disabled={missing(g) > 0} aria-checked={g.id === picked && !missing(g)} onClick={() => choose(g.id)}>
            <Cover id={g.id} emoji={g.emoji} />
            <span>
              {g === starter && <small className="starter">{t('easyFirst')}</small>}
              <b>{g.title}</b>
              {missing(g) > 0 ? (
                <small>{missing(g) === 1 ? t('missingOne') : t('missing', missing(g))}</small>
              ) : (
                g.desc && <small>{g.desc}</small>
              )}
            </span>
            {g.played && (
              <span className="won" aria-label={g.won ? t('won', g.won) : t('played')}>
                {g.won ? `👑 ${g.won}` : '✓'}
              </span>
            )}
          </button>
        ))}
      </div>
      {view.extraTime != null && (game?.kind === 'party' || game?.id === 'schoggi' || picked === '?') && (
        <label className="switch pace">
          <span>{t('extraTime')} <b>+50%</b></span>
          <input type="checkbox" role="switch" checked={extra} onChange={(e) => setExtra(e.target.checked)} />
        </label>
      )}
      <button
        className="btn"
        disabled={!ready || started}
        onClick={() => {
          setStarted(true)
          onStart(picked, extra)
        }}
      >
        {started ? t('starting') : ready ? t('go') : t('pickGame')}
      </button>
      {view.ceremony && (
        <button className="btn quiet" disabled={started} onClick={onCeremony}>
          🏆 {t('awards')}
        </button>
      )}
    </div>
  )
}

/** The game's cover from the TV; its emoji if this app does not know the game yet. */
function Cover({ id, emoji = '🎲' }: { id: string; emoji?: string }) {
  const [missing, setMissing] = useState(false)
  if (missing) return <span className="game-emoji" aria-hidden="true">{emoji}</span>
  return <img className="cover" loading="lazy" decoding="async" src={`/covers/${id}.jpg`} alt="" width={68} height={68} onError={() => setMissing(true)} />
}
