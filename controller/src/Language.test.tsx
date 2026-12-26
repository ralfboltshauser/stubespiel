import { renderToStaticMarkup } from 'react-dom/server'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { LanguageProvider } from './Language'
import { copyFor, initialLanguage, languages, messages, saveLanguage } from './messages'
import { Connection } from './net/connection'
import type { HostMessage } from './net/protocol'
import { Join } from './views/Join'
import { Lobby } from './views/Lobby'

let link: Connection
vi.mock('./store', () => ({
  useConnection: () => link.snapshot(),
  AVATARS: ['kuh'],
}))
vi.mock('./motion/sensors', () => ({ useMotionStatus: () => 'unsupported', usePrefersTouch: () => false }))

beforeEach(() => {
  vi.stubGlobal('location', { search: '' })
  vi.stubGlobal('navigator', { languages: ['nl', 'es-MX'] })
  vi.stubGlobal('localStorage', { getItem: () => null })
})

afterEach(() => {
  vi.useRealTimers()
  vi.unstubAllGlobals()
})

describe('phone language', () => {
  it('uses the URL, explicit preference, or first supported browser language in order', () => {
    const setItem = vi.fn()
    expect(initialLanguage()).toBe('es')
    vi.stubGlobal('localStorage', { getItem: () => 'it', setItem })
    expect(initialLanguage()).toBe('it')
    location.search = '?r=ABCD&lang=FR-CH'
    expect(initialLanguage()).toBe('fr')
    location.search = '?lang=unknown'
    expect(initialLanguage()).toBe('it')
    saveLanguage('en')
    expect(setItem).toHaveBeenCalledWith('stube.lang', 'en')
  })

  it('falls back to Swiss German when storage is blocked and no language matches', () => {
    vi.stubGlobal('localStorage', undefined)
    vi.stubGlobal('navigator', { language: 'ja-JP' })
    expect(copyFor(initialLanguage()).locale).toBe('de-CH')
    expect(() => saveLanguage('fr')).not.toThrow()
  })

  it('provides every message and its substitutions in each language', () => {
    for (const [key, row] of Object.entries(messages)) {
      expect(row, key).toHaveLength(languages.length)
      for (const entry of row) {
        expect(entry.trim(), key).not.toBe('')
        expect(entry.split('{}').length, key).toBe(row[0].split('{}').length)
      }
    }
    expect(copyFor('en').t('won', '$&')).toBe('Won by $&')
  })

  it('keeps display punctuation and keypad decimal separators in sync', () => {
    for (const lang of languages) {
      const { show, decimal } = copyFor(lang)
      expect(show(2.5)).toBe('2' + decimal + '5')
      expect(decimal).toBe(lang === 'de' || lang === 'en' ? '.' : ',')
    }
    expect(copyFor('fr').pointsLabel(0)).toBe('point')
    expect(copyFor('en').pointsLabel(0)).toBe('points')
    expect(copyFor('it').pointsLabel(-1)).toBe('punto')
  })

  it('follows the room on welcome and live updates, then restores the phone preference', () => {
    vi.useFakeTimers()
    const channel = { onmessage: (_: { data: string }) => {} }
    const listeners = new Map<string, () => void>()
    vi.stubGlobal('window', { setInterval, addEventListener: listeners.set.bind(listeners) })
    vi.stubGlobal('document', { addEventListener: vi.fn() })
    vi.stubGlobal('WebSocket', class { close() {} })
    vi.stubGlobal('RTCPeerConnection', class {
      createDataChannel() { return channel }
      close() {}
    })
    link = new Connection('test-phone')
    const profile = { name: 'Sam', avatar: 'kuh' }
    const join = () => renderToStaticMarkup(
      <LanguageProvider>
        <Join phase="idle" refused={false} initialCode="" initial={profile} onJoin={vi.fn()} onCancel={vi.fn()} />
      </LanguageProvider>,
    )
    const lobby = (chef: boolean) => renderToStaticMarkup(
      <LanguageProvider>
        <Lobby view={{ v: 1, kind: 'lobby', chef, games: [{ id: 'one', title: 'Test' }] }}
          onPeek={vi.fn()} onStart={vi.fn()} onCeremony={vi.fn()} />
      </LanguageProvider>,
    )
    const receive = (m: HostMessage) => channel.onmessage({ data: JSON.stringify(m) })
    expect(join()).toContain('Tu nombre')
    link.join('ABCD', profile)
    receive({ t: 'welcome', pid: 'test-phone', code: 'ABCD', name: 'Sam', seat: 1, color: '#ff8800', lang: 'fr' })
    expect(lobby(true)).toContain('Langue du groupe')
    expect(lobby(false)).not.toContain('<select')
    receive({ t: 'language', lang: 'it' })
    expect(lobby(false)).toContain('Sei in gioco!')
    expect(lobby(true)).toContain('Scegli un gioco')
    listeners.get('pagehide')!()
    expect(link.snapshot().phase).toBe('reconnecting')
    expect(lobby(true)).toContain('Scegli un gioco')
    link.leave()
    expect(join()).toContain('Tu nombre')
    // A TV from before language support only supplies German game text.
    link.join('ABCD', profile)
    receive({ t: 'welcome', pid: 'test-phone', code: 'ABCD', name: 'Sam', seat: 1, color: '#ff8800' })
    expect(lobby(true)).toContain('Wähle ein Spiel')
  })
})
