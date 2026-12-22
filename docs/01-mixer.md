# Mixer and voice workflow

[Overview](../README.md) · [Next](02-hardware.md)

The [current preview](../README.md) supports typed and push-to-talk simulator requests, manual rehearsal panels, portable labels and a compact window. The live workflow below is the release target.

## Codex Voice with the mixer beside it

**Start in a fresh Codex voice conversation on the Mac.** With the mixer closed, say “Give the drummer a little more Main Keys.” Codex should recognize a live mixing request, open the Qu-32 app beside the conversation and use its visible controls. No separate “open the mixer” instruction, app switching, repository selection or repeated command should be needed after setup.

![Illustration of Codex Voice beside the Qu-32 monitor send](images/codex-side-window.png)

| Codex conversation | Qu-32 side window |
|---|---|
| “Give the drummer a little more Main Keys.” | Open or reveal the existing window. Show **Connecting**, then the verified desk, profile and live mix. Connecting alone sends no mix change. |
| Codex submits the request in the visible command bar. | Show **Main Keys → Drummer’s monitor**, the current send, its proposed change and any shared destinations. Highlight the exact strip and adjust once if allowed. |
| “Main Keys went up half a decibel in the drummer’s monitor. The room stayed the same.” | Show the before and after values and **Verified** only when confirmed by the desk. This example assumes a supported half-decibel step and an isolated path. |
| “A bit more.” Then “Undo that.” | Reuse the same verified send while context is current. Undo only the second change. Stop if the engineer has moved it by hand. |

### How it should feel

Keep the conversation visible and the mixer in a compact, resizable dark Mac window alongside it. Use the same faders, meter colors, channel names and active mix selector as in the full view. Remember the user’s chosen window position. Keep Codex Voice active while the mixer opens, with no second listening microphone in the mixer app. Show the active destination, target strip, live meter, numeric level, most recent result, **Stop Assistant** and **Undo** without scrolling. The engineer can expand to the full mixer or take over at the desk.

### One-time setup on each Mac

- Offer a personal [Codex skill](https://learn.chatgpt.com/docs/build-skills) for Qu-32 mixing. Teach it to distinguish live instructions from examples, questions, negations and discussions about developing the app. A fresh conversation should work outside the software project. If automatic selection fails, “Use the Qu-32 mixer” is the explicit fallback.
- Use [Codex desktop voice](https://learn.chatgpt.com/docs/features/voice) with [Computer Use](https://learn.chatgpt.com/docs/computer-use) on a supported Mac. Complete microphone, Screen Recording, Accessibility and target-app approvals as applicable. Account, workspace and system permissions still apply. Verify the setup first with a read-only request such as “Which mix is the drummer using?”
- Treat this as an optional way to operate the standalone mixer. Codex Voice may use online services and see the allowed window. Keep the Mac app’s own voice, typing, audio analysis and manual controls usable offline. Do not route mixer audio into the Codex microphone or spoken replies into the PA, livestream or Logic.

### Rules for operating the window

1. **Open once.** Launch only for an actual mixer task. Reuse an existing instance and connection. Wait for a current desk read and a matching profile. If the desk is missing, the app is in demo mode, or startup fails, report what happened and discard the request. Never replay it later.
2. **Use the interface.** Codex should use the visible command field, labeled controls and exact step buttons. Avoid estimating fader distances by dragging. Use the same app checks for every action. No direct MIDI writes from Codex. A request for a manual-only control gets guidance. Codex must never click through to the engineer’s controls to bypass that restriction.
3. **Check the result.** Read the on-screen result before reporting success. If the app asks a question, relay it in Codex and wait. If the outcome is uncertain, inspect recent changes before doing anything else. Never submit the same relative adjustment twice because the display was slow.
4. **Leave control with the operator.** Keep the window open for follow-ups. Cancel pending work on Stop, a conflicting manual edit, a changed scene or a lost connection. Stopping the voice conversation must never mute the desk. The app’s own Stop button remains directly accessible.

Automatic skill selection, launching and positioning the window, and completing a spoken command without a focus interruption are acceptance tests for the future build. The design assumes a separate native Mac window alongside Codex. It does not require embedding the mixer inside the Codex interface.

## A full mixer with voice built in

**Use dark mode by default in both windows.** Follow the familiar [Mixing Station mixer layout](https://mixingstation.app/docs/mixing/) and its [layer and sends-on-faders workflow](https://mixingstation.app/ms-docs/layers/). Use charcoal strips with color-coded channel names, small EQ displays, distinct mute and solo states, vertical signal meters, calibrated faders and numeric dB readouts. Red marks an active mute. A bright outline and text identify the selected strip. Every state should also be legible without relying on color.

Place mix destinations on the right and layer tabs along the bottom. Keep the selected mix name and master strip visible while changing layers. The compact Codex view shows fewer strips at the same readable scale, centered on the current target. Opening the full window preserves the destination, selection and command history. Changing the window size never changes a desk parameter.

Open to a familiar bank of channel strips with a fixed master strip and a clearly labeled destination. Keep the command bar in reach on every page. The proposed default is silent, on-screen replies so the app adds no sound to the service. A volunteer can say “less keys in the room” from any screen without finding the right bank first.

- **Top bar** — Desk name, connection freshness, USB analysis status, current mix, Stop Assistant and Undo. Show “Room · Main LR” or a named monitor prominently with text and color. Always distinguish an offline demonstration from a connected desk.
- **Channel banks** — All 32 mono channels, stereo channels, effects returns, groups, mixes, matrices, control groups and mains. Each strip has a name, meter, fader, value, mute state and relevant pan control. Keep the selected channel visible across bank changes. Support a custom church bank with frequently used sources.
- **Sends on faders** — Select a programmed mix to show how much of each source goes there. The master strip now controls that mix. Put the destination above the faders and make “Back to room” a single action. Changing the view alone sends no mixer command.
- **Channel detail** — Show source, gain or trim, filter, gate, EQ, compressor, delay, effects, routing and metering as supported. Show explicit reasons for read-only controls. Expose advanced settings without making volunteers use them.
- **Command bar** — Hold a key or button to talk, or type. Show the transcript, what the app understood, the destination and the outcome. Highlight the affected strip. A request for the drummer’s monitor must still target that monitor when the engineer is looking at the room mix.
- **History** — A short list of changes with source, destination, before and after values, and hardware verification. Explain any skipped change in everyday language. Stop Assistant cancels pending assistant actions without muting the room. Undo is a separate action.

### Make each Sunday quicker

On the first visit, suggest friendly names from the desk, then fill only the gaps. The operator can say “Call this input Main Keys,” “The drummer uses Mix 2,” or “That’s the pastor’s wireless.” Store aliases locally. On later visits, compare the current desk, channel labels, input sources, routing and known USB map with the saved church profile. Keep matches, flag changes, and ask about uncertain items before using those nicknames. Never silently rename channels on the board.

## The Sunday workflow

Live instruments and microphones are the priority. The engineer mixes both the room and the livestream during the service. Logic also records and plays back audio, with playback typically coming later. Treat playback as a separate source when selected. Never switch an input from live to USB on the basis of a nickname.

| Request | Expected behavior |
|---|---|
| “The main keys are too loud.” | Start with the room, even if the app is showing a monitor. Identify the live instrument, measure the current passage and examine its other routes. Make a bounded room adjustment only if it leaves protected feeds alone. |
| “Turn down the keys on the stream.” | Use the confirmed stream path. If there is only one shared feed, say so. Do not move the house fader and label the result stream-only. |
| “Turn down gain 5 dB.” | Ask “Which input?” Do not assume the most recent, loudest or selected channel. Show the target on the named input and explain that preamp gain and digital trim are always manual. |
| “The drummer needs more keys.” | Locate the drummer’s programmed mix and adjust just the Main Keys send. Do not raise the entire monitor. |
| “Play it back.” | Leave Logic’s transport and the Qu source routing untouched. Playback control is outside the initial assistant workflow. |

**Protected feeds for room requests** are musicians’ monitors and the livestream. Compression affecting the stream is always manual, even if the speaker asks to alter both feeds. For other allowed controls, if a room move also changes either, ask a focused question such as “The stream follows this fader. Do you want both quieter, or should I leave it?” If the operator requests the room alone and the paths cannot be separated, make no change. If the path is unknown, identify the routing first.

Subs and Logic tracks are not automatically protected from ordinary room moves. Still show known effects on those feeds. Always assume Logic is recording, even when Logic is closed. No assistant command can move preamp gain or digital trim. A user who explicitly says “only” or “leave the recording alone” adds a constraint for that request.

### The livestream feed

The church uses a dedicated Qu-32 mix or matrix. Identify the exact one during setup. For a dedicated mix, trace each input’s send and pre/post state. For a matrix, trace its upstream mixes, groups or LR feed. A matrix fed only by LR may have its own output level without an independent Main Keys control. Never turn down the entire stream to solve one loud instrument.

### How a DCA differs from a programmed mix

A programmed mix sends audio somewhere. A DCA controls the assigned channels together without creating another audio path. The Qu-32 has four DCA groups. A DCA fader affects post-fader paths while a DCA mute affects both pre- and post-fader sends. A monitor that ignores a DCA fader move can still go silent on mute. See [Qu reference guide, section 9.13](https://www.allen-heath.com/content/uploads/2023/06/Qu-Mixer-Reference-Guide-AP9372_10.pdf#page=43).

Read all four membership lists, levels and mute states. Show overlapping assignments and any output masters in the group. Adding channels to a group that is already muted or away from 0 dB can alter the mix immediately. Never assume an unnamed group is empty. A saved nickname only counts as a match if membership still agrees.

**Setup** — Use an existing DCA when its membership matches the request. Let the engineer select specific channels manually for an empty slot in the app. Recheck that the slot is free, unmuted and at unity before assigning members. Verify the resulting member list. Never overwrite an occupied group, even when importing a profile. If all four are used, explain why another hardware DCA cannot be created.

**Mute behavior** — Allow explicit mute and unmute requests for a named input channel or named DCA. “Mute the band” requires a verified Band DCA. If the scope or shared effects are unclear, show the affected channels and destinations and ask what the speaker means. If the user requests only the room, do not use a group mute that cuts monitors or the stream. Keep output master mutes, separate mute groups and any DCA containing a protected output master manual. Never unmute a parent group automatically to make a single input audible.

## What people at church could say

### “Turn down gain 5 dB.”

**Ask** “Which input do you mean?” Always get an explicit channel for gain. A selected strip or the last voice target is insufficient. A reply of “Main Keys” completes that specific question. Assume recording is active every time. Show the preamp control and calculate the target for the engineer. Both preamp gain and digital trim are manual. Send no change.

**Translate** “Turn down by 5” is relative. “Set to −5” is absolute. For example, for a local mic preamp at +30 dB, display “Target +25 dB. Preamp gain is manual to protect recording. No change made.” A USB playback channel may use digital trim instead. Check whether a stage-box preamp feeds other channels. Never silently substitute the fader or trim for a requested preamp change.

**Impact** Show the actual input, current and proposed values and which feeds may change, including monitors and recording. Require a fresh current value and a verified source. Show the closest supported value if the desk cannot represent the request exactly. Decline out-of-range moves.

### “The main keys are too loud. Adjust the compressor.”

**Start with the room mix** when no destination is named. Check which other feeds would move. If the evidence is unclear, ask “Are they too loud all the time, or just when the player hits hard?” A compressor can catch loud notes while a level adjustment changes the whole part.

**Translate** Resolve Main Keys to its confirmed live mono input, stereo input or linked pair. Read existing compressor settings, its enabled state and gain reduction while the musician plays. If the overall part is too loud, explain why a level adjustment may fit better and ask which result they want. If peaks jump out, check the stream path before choosing a small, reversible compressor adjustment. Check threshold, ratio and makeup gain in context. Never apply a universal keyboard preset.

**Protect the stream** If the compressor affects the livestream, keep it manual even for an explicit request. If the path is unknown, do not change it. For example, “This compressor also changes the stream. I’ve highlighted it for you. I can turn down just the room instead.” Offer that alternative only when it really is isolated. Never make the substitution silently.

**Verify** If the stream is unaffected, check monitor impact, ask about any shared effect and keep both sides of a stereo instrument together. After an allowed adjustment, compare the same musical phrase during rehearsal and ask whether it helped.

### “Use bus number …”

**Ask** “Which sound goes to that bus, and what should change?” Give the local name alongside the desk name. A send controls how much of one source goes somewhere. A master changes the whole destination.

| Request | Control to consider | Stop and clarify when |
|---|---|---|
| “More keys in the drummer’s monitor.” | Keys send to the drummer’s confirmed mix. | The monitor is shared, the send is off, or “keys” matches multiple instruments. |
| “More reverb on the lead singer.” | That voice’s send to the verified reverb effect. | The effect is unknown, used as an insert, or a shared return would change other voices. |
| “Less delay on the worship leader.” | Clarify echo amount, echo timing, or a sound arriving late. For less echo, check the vocal’s delay send. | The request might refer to loudspeaker alignment, input delay or shared effect timing. |
| “Less kick in the subs.” | Kick send to a verified independent sub feed. | Subs follow the main mix or an external processor controls them. Do not guess a bus number or change a crossover. |
| “Turn bus 3 down.” | Read back the mapped destination. Confirm whether the request means the entire mix or one source in it. | No mapping exists, the route changed, or more than one type of bus matches. |

A Qu-32 has distinct mix, effects, group and matrix controls. The numbered mixes include mono 1–4 and stereo 5–6, 7–8 and 9–10. Resolve “bus 5” against the programmed mixes first and say “Mix 5–6” if that is the match. Do not switch silently to FX, a group or a matrix. See the [Qu routing guide](https://www.allen-heath.com/content/uploads/2023/06/Qu-Mixer-Reference-Guide-AP9372_10.pdf) and [MIDI parameter definitions](https://www.allen-heath.com/content/uploads/2023/06/Qu_MIDI_Protocol_V1.9.pdf#page=6).

### When someone has no technical vocabulary

- **“I can’t hear the pastor.”** Check the room by default. Check the mic signal, channel and group mutes, assignments and destination level. Say what the desk shows, such as “The mic has signal, but its group is muted.” Never unmute the other microphones by accident.
- **“The singing sounds muddy.”** Find out if it affects one voice or the whole room. Inspect processing and offer a listening comparison during rehearsal. Meters cannot diagnose room reflections.
- **“A little more … that’s enough … go back.”** Reuse a recent verified level or send target only in the same short conversation. Gain always requires a named input. Stop ends pending changes. Undo restores the previous value only if nobody has changed it since.

---

[Overview](../README.md) · [Next](02-hardware.md)
