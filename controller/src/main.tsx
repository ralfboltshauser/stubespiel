import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import { LanguageProvider } from './Language'
import { App } from './App'
import { unlockAudioOnTap } from './fx'
import { initSensors } from './motion/sensors'
import { initPhone } from './phone'
import './styles.css'

unlockAudioOnTap()
initSensors()
initPhone()

// The keyboard covers the page on iOS instead of shrinking it; follow the visible part.
const vv = window.visualViewport
const fit = () => {
  if (vv && vv.scale > 1.01) return // zoomed in by hand
  const root = document.documentElement.style
  root.setProperty('--app-h', `${vv?.height ?? window.innerHeight}px`)
  root.setProperty('--app-y', `${vv?.offsetTop ?? 0}px`)
}
fit()
vv?.addEventListener('resize', fit)
vv?.addEventListener('scroll', fit)
window.addEventListener('resize', fit)

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <LanguageProvider><App /></LanguageProvider>
  </StrictMode>,
)
