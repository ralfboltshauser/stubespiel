import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react'
import { copyFor, initialLanguage, languageNames, languageOf, languages, saveLanguage, type Language } from './messages'
import { connection, useConnection } from './store'

const Copy = createContext(copyFor('de'))
export const useCopy = () => useContext(Copy)
const Choose = createContext<(lang: Language) => void>(() => {})

export function LanguageProvider({ children }: { children: ReactNode }) {
  const { phase, me, view } = useConnection()
  const [preference, setPreference] = useState(initialLanguage)
  // Room updates are temporary. Only an explicit selection changes this phone's preference.
  const playing = phase === 'online' || phase === 'reconnecting'
  const lang = playing ? languageOf(me?.lang) ?? 'de' : preference
  const copy = useMemo(() => copyFor(lang), [lang])
  useEffect(() => {
    document.documentElement.lang = copy.locale
    document.querySelector('meta[name="description"]')?.setAttribute('content', copy.t('description'))
  }, [copy])

  function choose(next: Language) {
    if (playing) {
      if (view?.kind !== 'lobby' || !view.chef) return
      connection.input(view.v, { language: next })
    }
    setPreference(next)
    saveLanguage(next)
    const url = new URL(location.href)
    url.searchParams.set('lang', next)
    history.replaceState(history.state, '', url)
  }

  return <Copy.Provider value={copy}><Choose.Provider value={choose}>{children}</Choose.Provider></Copy.Provider>
}

export function LanguageSelect({ room = false }: { room?: boolean }) {
  const { lang, t } = useCopy()
  const choose = useContext(Choose)
  return (
    <label className="language">
      {room && <span>{t('roomLanguage')}</span>}
      <select
        value={lang}
        aria-label={t(room ? 'roomLanguage' : 'language')}
        onChange={(e) => choose(e.target.value as Language)}
      >
        {languages.map((code) => <option key={code} lang={code} value={code}>{languageNames[code]}</option>)}
      </select>
    </label>
  )
}
