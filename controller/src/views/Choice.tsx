import { useConnection } from '../store'
import { useCopy } from '../Language'
import { Pic } from './Pic'
import { useState } from 'react'
import type { ChoiceView, Option } from '../net/protocol'
import { accentStyle, Prompt, useSettling } from '../ui'

export function Choice({ view, onSend }: { view: ChoiceView; onSend: (id: Option['id']) => void }) {
  const { t } = useCopy()
  const [picked, setPicked] = useState<Option['id'] | null>(null)
  const { pendingView } = useConnection()
  const settling = useSettling()
  return (
    <div className="fill pop">
      <Prompt>{view.prompt}</Prompt>
      <div className={`options ${view.style ?? 'list'}`} data-done={picked != null || undefined} inert={settling || picked != null}>
        {view.options.map((o) => (
          <button
            key={o.id}
            className="option"
            data-colored={o.color ? true : undefined}
            style={o.color ? accentStyle(o.color) : undefined}
            aria-pressed={picked === o.id}
            onClick={() => {
              setPicked(o.id)
              onSend(o.id)
            }}
          >
            {o.emoji && <span className="option-emoji" aria-hidden="true"><Pic e={o.emoji} /></span>}
            <span>{o.label}</span>
          </button>
        ))}
      </div>
      <p className="sub foot" role="status">{picked == null ? '\u00a0' : pendingView === view.v ? t('sendingToTV') : `${t('sent')} ${t('watch')}`}</p>
    </div>
  )
}
