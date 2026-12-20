# Qu-32 for Mac

**A standalone mixer with built-in voice control for the church**

Planning stage · No mixer software has been built or tested yet.

Give the sound engineer and volunteers a full mixer on their Mac that also understands ordinary English. A person can name a control precisely or describe what sounds wrong. The app reads the desk, works out which sound and destination they mean, changes the right control and reports what actually happened. The engineer can always take over at the console.

## Read the plan

| Chapter | What it covers |
|---|---|
| [1. Mixer and voice workflow](docs/01-mixer.md) | Screen layout, named inputs and example requests. |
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
- **Interaction.** A full Mixing Station-style mixer with built-in English push-to-talk, typing and on-screen responses. No required ChatGPT Voice, Skydive or Mixing Station integration. The software should control the actual desk.
- **Hardware.** The original Allen & Heath Qu-32, an M-series Mac, the existing USB-B to USB-C connection and a local network connection for reading and controlling the mixer.
- **Vocabulary.** Main Keys is an input. “Bus number” means a programmed mix on this desk. The exact numbers and purposes come from the connected mixer and church setup.
- **Audio.** Analyze individual USB channels continuously from the first release. Keep the music, speech, analysis and language model on the Mac. No API fees or internet requirement during operation.
- **Actions.** Execute clear in-range requests immediately, including input gain and compression. Ask for missing details. Never adjust the mix autonomously. Phantom power, scene recall, repatching and shutdown stay manual.
- **Targets.** Ask which input if a gain request omits it. Default general level complaints to the room mix. Ask when a protected feed would change.
- **Scope.** Work toward all remotely exposed controls. Protect Logic recording and playback. Test coexistence with Mixing Station on the same Mac, while remaining fully independent of it.
- **Sharing.** Engineers take turns. Give each person the same installable app and a portable church profile. Remember matching nicknames and verify live state on every connection.
