/** What a browser on a phone does by itself and a game controller must not do. */

/**
 * iPhones offer "Undo Typing" when the phone is shaken after something was typed,
 * so every throw would bring up that dialog. WebKit forgets all typing on the page
 * when any frame in it closes, so an empty one is opened and closed again.
 */
export function forgetTyping() {
  const f = document.createElement('iframe')
  f.hidden = true
  f.tabIndex = -1
  document.body.append(f)
  f.remove()
}

const typing = () => document.activeElement?.matches('input:not([type=radio],[type=range],[type=checkbox]), textarea') ?? false

export function initPhone() {
  // Once the field is left; not between two fields, that would only cost time.
  document.addEventListener('focusout', () => setTimeout(() => !typing() && forgetTyping(), 60))
  // A field that is taken off the screen while in use says nothing: check before the phone is swung.
  addEventListener('stubespiel:motion', () => !typing() && forgetTyping())
  // Two thumbs on a game screen are not a wish to zoom. Text screens stay zoomable.
  for (const kind of ['gesturestart', 'gesturechange'])
    document.addEventListener(kind, (e) => document.querySelector('.app:is([data-kind=motion],[data-kind=draw],[data-kind=record])') && e.preventDefault(), { passive: false })
}

/** A swipe from the edge or the back button must not throw anybody out of the game. */
export function holdPage(): () => void {
  const stay = () => history.pushState({ stay: true }, '')
  if (!history.state?.stay) stay()
  addEventListener('popstate', stay)
  return () => removeEventListener('popstate', stay)
}

type OldDocument = Document & { webkitFullscreenEnabled?: boolean; webkitFullscreenElement?: Element | null; webkitExitFullscreen?: () => void }
type OldElement = HTMLElement & { webkitRequestFullscreen?: () => void }
const doc = globalThis.document as OldDocument

/** Opened from the home screen: there is no browser around the page. */
export const standalone = () => matchMedia('(display-mode: standalone), (display-mode: fullscreen)').matches || (navigator as { standalone?: boolean }).standalone === true
export const isIphone = /iPhone|iPod/.test(navigator.userAgent)
export const canFull = () => !isIphone && !!(doc.fullscreenEnabled || doc.webkitFullscreenEnabled)
export const isFull = () => !!(doc.fullscreenElement || doc.webkitFullscreenElement)

export async function toggleFull() {
  try {
    if (isFull()) return void (await (doc.exitFullscreen?.() ?? doc.webkitExitFullscreen?.()))
    const root = document.documentElement as OldElement
    await (root.requestFullscreen?.({ navigationUI: 'hide' }) ?? root.webkitRequestFullscreen?.())
    // The screens turn themselves where needed; the browser turning them too would disturb a throw.
    await (screen.orientation as unknown as { lock?: (o: string) => Promise<void> }).lock?.('portrait')
  } catch {
    /* not allowed here; everything works without */
  }
}

let tick: HTMLLabelElement | null = null
/** iPhones know no web vibration, but their switch gives a small tap in the hand. */
export function haptic() {
  if (!isIphone) return
  if (!tick) {
    tick = document.createElement('label')
    const s = document.createElement('input')
    s.type = 'checkbox'
    s.setAttribute('switch', '')
    tick.append(s)
    tick.style.display = 'none'
    tick.ariaHidden = 'true'
    document.head.append(tick)
  }
  tick.click()
}
