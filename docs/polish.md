# Living-room playtest and release checklist

The first test is whether a newcomer can join, understand whose turn it is, and tell whether a gesture or answer arrived without asking the host. The second is whether all ten people can keep playing through an interruption. Test the same paths with sound muted and with reduced motion enabled.

## What to borrow from other games

- [Jackbox Party Packs](https://support.jackboxgames.com/hc/en-us/articles/15794801592855-What-accessibility-features-are-available-in-your-games) offer extra response time and separate controls for distracting effects. Give the room more time for prompts while letting a full set of answers advance immediately.
- [Mario Kart 8 Deluxe](https://www.nintendo.com/jp/ichikara/aabpa/index_en.html) lets newcomers turn on steering and acceleration assistance. Let each person choose touch controls in advance and remember their choice.
- [Apple on haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics) recommends matching tactile intensity to the action. [Web vibration support varies](https://developer.mozilla.org/en-US/docs/Web/API/Navigator/vibrate), so keep visible feedback and make buzzing optional.
- [Xbox accessibility guidance](https://learn.microsoft.com/en-us/xbox/accessibility/accessibility-feature-tags) and the [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/full-list/) inform independent volume controls, redundant cues and testing with mixed abilities.
- Measure specific workloads before making changes, per [Godot's optimization guide](https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html). Use [canvas caching](https://developer.mozilla.org/en-US/docs/Web/API/Canvas_API/Tutorial/Optimizing_canvas) for pen input and [gesture-activated Web Audio](https://developer.mozilla.org/en-US/docs/Web/API/Web_Audio_API/Best_practices) for phone effects.

## Implementation order

1. [x] Fix silent throws. Provide distinct, brief cues for selection, action and outcome. Respect mute, browser restrictions, hidden tabs and reduced motion.
2. [x] Let each phone independently control haptics and choose touch before the first motion round. Make the settings usable on small screens.
3. [x] Distinguish queued answers from delivery. Keep reconnect messages and recovery controls readable. Avoid replaying stale actions or scores.
4. [x] Make the first game easy to choose. Offer extra thinking and drawing time for the entire room. Match the timer, grace period and scoring.
5. [x] Stop redundant sensor, timer, drawing and animation work. Avoid sending the game catalogue to guests. Bound overlapping TV effects.
6. [x] Cover disconnects, host handoff, small screens, feedback and game completion with automated checks. Record actual results below.

## Results for 1.1.0

- The same ten English lobby views went from 34,900 to 4,474 serialized UTF-8 bytes before transport overhead. A new host receives all 21 games on handoff.
- A burst of 30 simultaneous pops formerly created 30 audio players. It now uses three, with a pool of twelve across effects and two slots reserved for important cues.
- Rebuilding ten flexing fishing rods took about 2.11 ms per iteration before and 0.61 ms after in a local headless test of 60 iterations. This measures CPU work in the rod builder alone. Each rod now uses 287 strip vertices in place of 672 triangle vertices. The test compares all 224 triangles including winding.
- A headless phone browser joined a live local TV session with two bots. At 320 × 568 the host enabled extra time, chose a prompt and drew. The phone showed 120 seconds and the TV allowed 124 including the delivery grace period. Undo restored a cleared stroke, resizing to 390 × 844 retained it, and the next prompt accepted text.
- All 84 matches completed without script or dummy material errors. The headless engine still reports resource cleanup warnings at process exit. Check longer sessions on real hardware separately.
- Run `npm run check` for feedback, sensor lifecycle, delivery, timer, geometry and language checks. Run `bash tests/party.sh` for full matches at 3, 5 and 10 seats and a changing five-seat roster in every game. All Godot tests run headlessly.

## Hardware acceptance

- [ ] Try Safari on an iPhone and Chrome on Android. Decline permissions, switch to touch, then test tilt on a supported phone. Verify the TV direction with the phone flat and both edges lowered in turn.
- [ ] Give the first round to someone who rarely plays. Observe joining, selecting Ice Stock, answering a prompt and recovering from a locked screen without coaching.
- [ ] On the target Mac and TV, profile a ten-player match, a busy reveal and scene transitions. At 60 Hz target 16.7 ms per frame. Record slow frames and sustained memory growth after repeated matches. Headless simulation cannot establish GPU frame times.
- [ ] Listen from the sofa and try a supported vibrator. Check that short input cues are clear, the TV remains intelligible, and silent phones do not give away a private vote.
