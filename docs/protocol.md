# Stubespiel protocol

The TV app (Godot, `godot/`) is the host and decides everything. Phones run the
controller web app (`controller/`) and only render what the host tells them.

## Transport

- Signaling: public PeerJS server `wss://0.peerjs.com:443/peerjs?key=peerjs&id=<id>&token=<rand>&version=1.5.5`.
  Heartbeat `{"type":"HEARTBEAT"}` every 5 s.
- Host id: `stubespiel-<code>` (code = 4 letters, shown on the TV, in the join URL as `?r=CODE&lang=de`).
- The phone sends OFFER, the host answers. **The server closes any socket whose
  message does not look like the official PeerJS client's**, so use exactly:
  - OFFER `payload: {sdp:{type:"offer",sdp}, type:"data", connectionId:"dc_stube", label:"dc_stube", reliable:true, serialization:"raw", browser:"chrome"}`
  - ANSWER `payload: {sdp:{type:"answer",sdp}, type:"data", connectionId, browser}`
  - CANDIDATE `payload: {candidate:{candidate,sdpMid,sdpMLineIndex}, type:"data", connectionId}`
- Two pre-negotiated data channels, created by both sides before the offer:
  - `game` (`negotiated:true, id:1`), reliable: all JSON messages below
  - `fast` (`negotiated:true, id:2, ordered:false, maxRetransmits:0`): `motion` samples only
- All messages are JSON text with a `t` field.

## Language

One room plays in one language. The TV accepts `de` (Swiss Standard German, default), `en`, `fr`, `it` and `es`. The QR parameter localizes the join screen. The TV sends the current language on every welcome, including reconnects. A host change in the lobby sends a language message followed by refreshed views with new IDs. The controller translates local controls and renders the supplied game content verbatim. IDs, player names and user answers stay unchanged.

## Phone → host

| t | fields | meaning |
|---|---|---|
| `hello` | `pid`, `name`, `avatar` | first message on every connection. `pid` is a random id kept in localStorage, so a reconnect gets its seat back |
| `input` | `v`, `value`, `n` | answer to the current view; `v` must echo the view's `v` or it is ignored. `n` is random per answer: after a reconnect the phone may repeat it, and Room drops the repeat |
| `motion` | see motion views | sensor stream on the `fast` channel |
| `clip` | `v`, `i`, `n`, `d` | piece `i` of `n` (at most 64) of a voice recording for a `record` view: base64 of 16-bit mono PCM at 16 kHz, last sample first. Pieces come in order; `i` = 0 starts over. Room hands the whole on as one input `{pcm: PackedByteArray}` |
| `rename` | `name`, `avatar` | change name or avatar from the lobby |
| `sound` | `music`, `fx` (0..10) | set the volumes of the TV; any phone may, in any screen |
| `react` | `e` (one of 😂 👏 😱 🔥 ❤️ 🧀) | an emoji that flies over the TV; at most one per 140 ms, ignored while the view is `secret` |
| `ping` | `at` | host answers `pong` with the same `at` |

## Host → phone

| t | fields | meaning |
|---|---|---|
| `welcome` | `pid`, `seat`, `color`, `name`, `code`, `lang` | seat confirmed; `color` is the player's color (#rrggbb) |
| `view` | `view` | replace the whole screen. `view.v` is its id, `view.kind` picks the screen |
| `fx` | `kind`, … | one-shot effect: `vibrate {ms}`, `sound {name}`, `flash {color}`, or a `skate` receipt (below) |
| `sound` | `music`, `fx` (0..10) | current volumes of the TV, after `welcome` and on every change |
| `language` | `lang` | room language changed in the lobby |
| `score` | `points`, `place` | standing in the running game, in the lobby that of the evening. `place` 0 = no points yet |
| `full` | | room has 10 players |
| `kicked` | | the host removed this player |

## Views

Every view may carry `title` (small heading) and `accent` (#rrggbb).

| kind | fields | input value |
|---|---|---|
| `lobby` | `chef` (bool: this phone may pick the game), `games: [{id,title,emoji,desc,min,new,kind,played,won}]` (`games` only on the host phone since 1.1, `won` names the last winners), `extraTime` (optional host boolean), `here` (players online), `ceremony` (bool: enough played for the awards), `titles: [{emoji,title}]` | chef only: `{language: "fr"}`, `{start: id, extraTime?: boolean}`, `{start: "?"}` (draw a game), `{ceremony: true}`, `{peek: id}` (finger on a game: the TV lifts its cover) |
| `wait` | `text`, `emoji?`, `sub?`, `secret?` (no cheering: it would give the player away) | none |
| `text` | `prompt`, `placeholder?`, `max?` (default 60), `button?`, `drawing?: {strokes}` (shown above the field, same format as `draw`) | string |
| `choice` | `prompt`, `options: [{id,label,emoji?,color?}]`, `style?: "list"\|"big"\|"grid"` | option `id` |
| `number` | `prompt`, `unit?`, `min?`, `max?`, `step?` | number |
| `draw` | `prompt`, `seconds?` | `{strokes: [{c:"#hex", w:width(0..1000 units), p:[x0,y0,x1,y1,…]}]}`, coordinates 0..1000 on a square canvas |
| `motion` | `mode`, `prompt`, `hint?` | depends on `mode`, below |
| `record` | `prompt`, `say?` (syllables, separated by spaces), `hint?`, `seconds?` (default 8) | the recording as `clip` messages, below; `"again"` (play the original once more, may repeat); `"skip"` |
| `result` | `text`, `points?`, `rank?`, `emoji?`, `sub?`, `party?` (confetti) | none |

### Motion modes

Signs: `x` and `angle` are positive to the right, `y` towards the player, `spin` clockwise.

The phone measures timing-critical gestures itself and sends one result; steering
is streamed. iOS needs the motion permission, which the controller asks for in
the lobby with one tap. In `run` and `balance` keep the prompt independent
of the controls. Phones show `hint` with sensors or `touchHint` with the finger.
Both are optional. Rubbing in any direction gives speed. In `balance`, dragging
horizontally from the initial contact steers, and lifting the finger centres it.

| mode | phone sends |
|---|---|
| `swing` | one `input` `{power: 0..1, angle: -1..1, spin: -1..1}` after a forward swing; `spin` is how far the wrist turned. With `rink: {start, half, aim, ideal, stones}` in the view (metres) (`cans: [x, height, colour][]` draws a market stall from the front instead of the ice) the player sets only `angle` on the screen (`coach: true` numbers the steps for the first throw), and the phone streams `motion {aim}` ~16 Hz for the line on the TV |
| `sweep` | `motion {sweep: 0..1}` ~20 Hz while the player rubs the screen; `input "stop"` button (none with `tool: "reel"`, the fight in Eisfischen) |
| `tilt` | `motion {x: -1..1, y: -1..1}` ~30 Hz (phone held like a steering wheel, landscape); `input "boost"` button. `button: {label, emoji, wait?}` renames it; `wait` is the pause in seconds after each tap |
| `yank` | `motion {still: 0..1}` ~10 Hz (how calm the phone is), and one `input {strength: 0..1}` on a sharp upward jerk |
| `steady` | `motion {x, y}` ~30 Hz, phone held flat like a tray |
| `cup` | `motion {j, a, x, y, touch}` 20 Hz for a full cup: `j` height of the wave since the last message (0.34 stays in during slow music, 0.8 during fast), `a` how much the phone moves, `x`/`y` how the surface leans, `touch` 1 when played with the finger |
| `stick` | `motion {x, y}` ~30 Hz from a thumb stick on the screen (right and down are positive, length at most 1, 0/0 when let go); `input "boost"` from the big button next to it when the view has `button: {label, emoji, wait?}`. No sensor needed |
| `run` | `motion {v, e: 0..1, touch}` 20 Hz: how much the phone is being moved (below 0.06 it is held still, brisk shaking gives 0.5 and more), or rubbing the screen with `touch: 1`. `button.emoji` is the picture on the phone |
| `balance` | `motion {v, x: -1..1, e: 0..1, touch}` 30 Hz: `x` how far the phone leans to the left (-) or right (+), 1 = 30 degrees; `e` how much it is shaken (as in `run`). Both at once: shake for speed, lean to keep the balance. `button.emoji` is the picture |

### Gratwanderung

The TV sets `skate: "practice"` or `skate: "ride"` on a `balance` view.
Practice lasts 4–12 seconds, allowing everyone to try both sides without
scoring. The first tutorial keeps this view through a further four-second
arrow demonstration. Each ride starts with a separate `run` view for shaking.

- The phone sends `motion {v, stamp, x, e: 0, touch}` on the fast channel. The
  view ID `v` and increasing millisecond timestamp `stamp` let the TV discard
  late or reordered samples. A reconnect resets the timestamp check.
- The wire scale stays at 30° for full tilt. Both screens show steering after
  scaling to full strength at 18°. With `touch: 1` both use the unscaled drag.
  Releasing the finger centres the control.
- The TV replies to accepted samples at most about 11 times per second on
  the reliable channel with `fx {kind: "skate", v, stamp, x, cue, left, right}`.
  It echoes the phone timestamp and reports the applied steering `x`.
  The correction `cue` is −1 for left, 0 for centre or 1 for right. The
  boolean practice checks `left` and `right` latch at 32% steering each way.
- The phone shows its own reading immediately. Only a matching receipt less
  than 500 ms old can light the TV gauge. That age uses the phone's clock
  at both ends. Sensor silence for 250 ms clears the local gauge and stops
  transmission. The TV centres after 250 ms without a fresh sample.
- Older controllers can still steer with untagged packets. They receive no
  skating receipts.


### Delivery and timing in 1.1

An answer on the ordered channel stays pending until the phone receives a later pong or a replacement view. A pong proves delivery, not that a particular guess scored. After reconnecting, resend only if the TV still requests the same view. Lobby commands are transient. Motion samples use the separate fast channel and stop while the page is hidden.

Only a host with an `extraTime` field in the lobby sees the switch. Older hosts and phones can continue to use `{start: id}`. The flag scales introduction and answer windows by 1.5 for shared prompt games. Speed bonuses use the same scale. Recording lengths, four seconds of drawing grace and sports physics stay fixed.
