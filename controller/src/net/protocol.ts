/** Message shapes from docs/protocol.md. */

export type GameInfo = { id: string; title: string; emoji?: string; desc?: string; min?: number; new?: boolean; kind?: 'sport' | 'party'; played?: boolean; won?: string }
export type Option = { id: string | number; label: string; emoji?: string; color?: string }
export type MotionMode = 'swing' | 'sweep' | 'tilt' | 'yank' | 'steady' | 'cup' | 'stick' | 'run' | 'balance'

type Base = { v: number; title?: string; accent?: string }
export type LobbyView = Base & { kind: 'lobby'; extraTime?: boolean; chef?: boolean; games?: GameInfo[]; here?: number; ceremony?: boolean; titles?: { emoji: string; title: string }[] }
export type WaitView = Base & { kind: 'wait'; text?: string; emoji?: string; sub?: string; secret?: boolean }
export type TextView = Base & { kind: 'text'; prompt: string; placeholder?: string; max?: number; button?: string; drawing?: { strokes: Stroke[] } }
export type ChoiceView = Base & { kind: 'choice'; prompt: string; options: Option[]; style?: 'list' | 'big' | 'grid' }
export type NumberView = Base & { kind: 'number'; prompt: string; unit?: string; min?: number; max?: number; step?: number }
export type DrawView = Base & { kind: 'draw'; prompt: string; seconds?: number }
export type MotionView = Base & { kind: 'motion'; mode: MotionMode; skate?: 'practice' | 'ride'; touchHint?: string; prompt: string; hint?: string; rink?: Rink; coach?: boolean; button?: { label: string; emoji: string; wait?: number }; tool?: 'reel' }
/** Sheet for aiming a throw, metres; see docs/protocol.md */
export type Rink = { start: number; half: number; aim: number; ideal: number; stones: [number, number, string][]; cans?: [number, number, string][] }
/** Record the voice; `say` is shown big while singing. */
export type RecordView = Base & { kind: 'record'; prompt: string; say?: string; hint?: string; seconds?: number }
export type ResultView = Base & { kind: 'result'; text: string; points?: number; rank?: number; emoji?: string; sub?: string; party?: boolean }
export type View = LobbyView | WaitView | TextView | ChoiceView | NumberView | DrawView | MotionView | RecordView | ResultView

export type Stroke = { c: string; w: number; p: number[] }

export type Welcome = { t: 'welcome'; lang?: string; pid: string; seat: number; color: string; name: string; code: string }
export type SkateReceipt = { t: 'fx'; kind: 'skate'; v: number; stamp: number; x: number; cue: number; left: boolean; right: boolean }
export type Fx = SkateReceipt | { t: 'fx'; kind: 'vibrate' | 'sound' | 'flash'; ms?: number; name?: string; color?: string }
/** Volumes of the TV, 0..10. Same shape in both directions. */
export type TvSound = { music: number; fx: number }
/** Where this player stands; place 0 while there are no points yet. */
export type Standing = { points: number; place: number }
export type HostMessage =
  | Welcome
  | { t: 'language'; lang: string }
  | Fx
  | { t: 'view'; view: View }
  | ({ t: 'sound' } & TvSound)
  | ({ t: 'score' } & Standing)
  | { t: 'full' }
  | { t: 'kicked' }
  | { t: 'pong'; at: number }

export type Profile = { name: string; avatar: string }
