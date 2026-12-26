import { useCopy } from '../Language'
import { useEffect, useRef, useState } from 'react'
import { canFull, isFull, isIphone, standalone, toggleFull } from '../phone'

/** Hides the browser. iPhones only allow that from the home screen, so there it shows how. */
export function FullButton() {
  const { t } = useCopy()
  const [full, setFull] = useState(isFull)
  const dialog = useRef<HTMLDialogElement>(null)
  useEffect(() => {
    const on = () => setFull(isFull())
    const names = ['fullscreenchange', 'webkitfullscreenchange']
    names.forEach((n) => document.addEventListener(n, on))
    return () => names.forEach((n) => document.removeEventListener(n, on))
  }, [])
  if (standalone() && !full) return null
  if (canFull())
    return (
      <button className="speaker" aria-label={full ? t('exitFull') : t('fullscreen')} onClick={toggleFull}>
        <Corners full={full} />
      </button>
    )
  if (!isIphone) return null
  return (
    <>
      <button className="speaker" aria-label={t('fullscreen')} onClick={() => dialog.current?.showModal()}>
        <Corners full={false} />
      </button>
      <dialog ref={dialog} className="sound" aria-labelledby="full-title" onClick={(e) => e.target === e.currentTarget && dialog.current?.close()}>
        <div className="sound-body">
          <h2 id="full-title">{t('iphone')}</h2>
          <ol className="steps">
            <li>{t('tap')} <b>{t('share')}</b> <Share /></li>
            <li>{t('choose')} <b>{t('homeScreen')}</b></li>
            <li>{t('openIcon')}</li>
          </ol>
          <button className="btn" onClick={() => dialog.current?.close()}>{t('gotIt')}</button>
        </div>
      </dialog>
    </>
  )
}

const Corners = ({ full }: { full: boolean }) => (
  <svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <path d={full ? 'M9 4v5H4M15 4v5h5M9 20v-5H4M15 20v-5h5' : 'M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5'} />
  </svg>
)
const Share = () => (
  <svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <path d="M12 15V3M8 6.5L12 3l4 3.5M7 10H5v11h14V10h-2" />
  </svg>
)
