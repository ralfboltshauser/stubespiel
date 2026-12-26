import { useCopy } from '../Language'
import { useEffect, useRef, useState } from 'react'
import { phoneQuiet, playSound, setPhoneQuiet, phoneHaptics, setPhoneHaptics, supportsHaptics } from '../fx'
import { askForMotion, preferTouch, useMotionStatus, usePrefersTouch } from '../motion/sensors'
import type { TvSound } from '../net/protocol'
import { connection, useConnection } from '../store'

/** Speaker in the header: volumes of the TV, and whether this phone makes sounds. */
export function SoundButton() {
  const { t } = useCopy()
  const { sound } = useConnection()
  const [quiet, setQuiet] = useState(phoneQuiet)
  const [buzz, setBuzz] = useState(phoneHaptics)
  const touch = usePrefersTouch()
  const motion = useMotionStatus()
  const dialog = useRef<HTMLDialogElement>(null)
  if (!sound) return null
  const off = sound.music + sound.fx === 0

  return (
    <>
      <button className="speaker" aria-label={t('sound')} onClick={() => dialog.current?.showModal()}>
        <Speaker off={off} />
      </button>
      <dialog
        ref={dialog}
        className="sound"
        aria-labelledby="sound-title"
        onClick={(e) => e.target === e.currentTarget && dialog.current?.close()}
      >
        <div className="sound-body">
          <h2 id="sound-title">{t('tvSound')}</h2>
          <Slider label={t('music')} emoji="🎄" kind="music" sound={sound} />
          <Slider label={t('effects')} emoji="🔔" kind="fx" sound={sound} />
          <h2>{t('thisPhone')}</h2>
          <label className="switch">
            <span>{t('phoneSound')}</span>
            <input
              type="checkbox"
              role="switch"
              checked={!quiet}
              onChange={(e) => {
                setPhoneQuiet(!e.target.checked)
                setQuiet(!e.target.checked)
                playSound('pop')
              }}
            />
          </label>
          {supportsHaptics() && (
            <label className="switch">
              <span>{t('vibration')}</span>
              <input type="checkbox" role="switch" checked={buzz} onChange={(e) => {
                setPhoneHaptics(e.target.checked)
                setBuzz(e.target.checked)
              }} />
            </label>
          )}
          {motion !== 'unsupported' && motion !== 'denied' && (
            <label className="switch">
              <span>{t('useTouch')}</span>
              <input type="checkbox" role="switch" checked={touch} onChange={(e) => {
                preferTouch(e.target.checked)
                if (!e.target.checked && motion === 'ask') void askForMotion()
              }} />
            </label>
          )}
          <button className="btn" onClick={() => dialog.current?.close()}>
            {t('done')}
          </button>
        </div>
      </dialog>
    </>
  )
}

function Slider({ label, emoji, kind, sound }: { label: string; emoji: string; kind: keyof TvSound; sound: TvSound }) {
  const { t } = useCopy()
  // While a finger is on it, the slider follows the finger and not the TV's echo.
  const [held, setHeld] = useState<number | null>(null)
  useEffect(() => {
    if (held === null) return
    const id = setTimeout(() => setHeld(null), 700)
    return () => clearTimeout(id)
  }, [held])
  const value = held ?? sound[kind]
  return (
    <label className="volume">
      <span>
        <span aria-hidden="true">{value > 0 ? emoji : '🔇'}</span> {label}
        <b>{value > 0 ? value : t('off')}</b>
      </span>
      <input
        type="range"
        min={0}
        max={10}
        step={1}
        value={value}
        style={{ '--at': `${value * 10}%` } as React.CSSProperties}
        onChange={(e) => {
          const v = Number(e.target.value)
          setHeld(v)
          connection.volume({ ...sound, [kind]: v })
        }}
      />
    </label>
  )
}

const Speaker = ({ off }: { off: boolean }) => (
  <svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <path d="M4 9.5v5h3.5L12 18.5v-13L7.5 9.5z" fill="currentColor" />
    {off ? <path d="M16 9.5l5 5M21 9.5l-5 5" /> : <path d="M15.5 9a4.2 4.2 0 0 1 0 6M18 6.5a7.8 7.8 0 0 1 0 11" />}
  </svg>
)
