# Qu-32 for Mac

**A standalone mixer with built-in voice control for the church**

Plan agreed · 20 December 2026 · Implementation and hardware testing are deferred.

Give the sound engineer and volunteers a full mixer on their Mac that also understands ordinary English. In Codex Voice, a spoken mixer request should open the app alongside the conversation. Codex then uses the visible controls and reads back the result. A person can name a control precisely or describe what sounds wrong. The app reads the desk, works out which sound and destination they mean, changes the right control and reports what actually happened. The engineer can always take over at the console. The first hardware test will compare the desk’s current settings with individual USB audio tracks while Logic runs.

![Dark mixer layout with Main Keys selected for the drummer’s mix](docs/images/dark-mixer.png)

## Read the plan

| Chapter | What it covers |
|---|---|
| [1. Mixer and voice workflow](docs/01-mixer.md) | Codex Voice side window, mixer layout and example requests. |
| [2. Desk discovery and coverage](docs/02-hardware.md) | Connection, supported controls, Logic and Mixing Station. |
| [3. USB audio analysis](docs/03-audio.md) | Individual tracks, meters and the two directions of Logic audio. |
| [4. Local voice and control rules](docs/04-control.md) | Offline processing, immediate execution, protected feeds, limits and recovery. |
| [5. Mac installation and handoff](docs/05-sharing.md) | Independent Macs, distribution and the portable church profile. |
| [6. Delivery and version control](docs/06-delivery.md) | Implementation sequence, acceptance tests, Git workflow and releases. |
| [7. First rehearsal checklist](docs/07-rehearsal.md) | Hardware facts to collect and checks to run before use in a service. |

## One request at rehearsal

> “Can you give the drummer a little more of the main keys without changing the room?”

1. **Plug in.** Keep the USB-B to USB-C cable. Connect the laptop and the mixer’s rear Network port to the same local network. Start with a read of the live desk. Nothing moves.
2. **Identify.** Find the Main Keys input and the drummer’s programmed mix. If the desk only says “Mix 2,” ask who uses it. The mix number here is illustrative.
3. **Check.** Confirm the send is on, check for linked channels, and verify the destination does not feed the room. If other people share this monitor, say so before assuming it is personal.
4. **Adjust.** Increase only the amount of Main Keys sent to that monitor by a small supported step. Leave the keys’ input gain, room fader and monitor master alone.
5. **Report.** Once checked against the desk, display “Main Keys up one step in the drummer’s monitor. Room mix unchanged.” Offer Undo. Accept “a little more” while that target is still clear.
6. **Prove it.** Move the same control by hand and say “undo.” The app should leave the engineer’s new value in place and explain why.

The test passes when the intended control moves, the audience and other monitor settings remain unchanged, and a volunteer can describe what happened without knowing what a send is.

## What we agreed on

- **People.** The church sound engineer is the primary operator. Anyone using the laptop can ask in ordinary language. No accounts, approval queue or engineer sign-off in the initial workflow.
- **Interaction.** Use a dark, Mixing Station-style console in both the full and compact views. From Codex Voice, open or reuse the visible Qu-32 side window and operate it without a separate launch command. The standalone mixer also has built-in English push-to-talk and typing. No dependency on Skydive or Mixing Station.
- **Hardware.** The original Allen & Heath Qu-32, an M-series Mac, the existing USB-B to USB-C connection and a local network connection for reading and controlling the mixer.
- **Sunday.** Prioritize live microphones and instruments, the room and a dedicated livestream mix or matrix. Playback usually comes later.
- **Vocabulary.** Main Keys is a live input. “Bus number” means a programmed mix on this desk. The exact numbers and purposes come from the connected mixer and church setup.
- **Audio.** Analyze individual USB channels continuously from the first release. The mixer processes USB audio, built-in speech and language locally. Allow a one-time model download during installation. The mixer itself needs no paid model API or internet during operation. Optional Codex Voice uses its own account, connectivity and permissions.
- **Actions.** Execute clear in-range requests immediately, using small steps. Always assume Logic is recording. Preamp gain, digital trim and any compressor that affects the stream are manual only. Ask for missing details. Never adjust the mix autonomously. Phantom power, scene recall, repatching and shutdown stay manual.
- **Targets.** Ask which input if a gain request omits it. Default general level complaints to the room mix. Ask before a room change spills into monitors or the livestream.
- **Groups.** Reuse existing DCAs. An engineer can manually configure free slots. Only named channels and named DCAs can be muted or unmuted through the assistant. Output master mutes are manual.
- **Scope.** Work toward all remotely exposed controls. Protect Logic recording and playback. Test coexistence with Mixing Station on the same Mac, while remaining fully independent of it.
- **Sharing.** Engineers take turns. Give each person the same installable app and a portable church profile. Remember matching nicknames and verify live state on every connection.

## How the first build will prove the idea

| Input to the app | First thing to prove | If unavailable |
|---|---|---|
| Network from the Qu-32 | Identify the desk, read the running mix and track physical edits. | Do not send changes. Keep the offline demonstration separate. |
| USB from the same desk | Map the audio the Mac receives and measure each available source while Logic records and plays back. | Explain which measurements are missing. Leave the current patch intact. |
| Operator’s microphone or keyboard | Turn English into one verified target, action and destination. | Ask for what is missing. Keep manual controls available when speech fails. |
| Portable church profile | Recognize names like Main Keys and the drummer’s monitor on the next engineer’s Mac. | Use desk names and request identification for unresolved paths. |

**First milestone** — Show the live Qu-32 alongside individual USB measurements without sending a single mix change. Build the first two-way adjustment on an isolated monitor send only after both views agree with the physical setup.
