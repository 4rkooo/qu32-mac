# Qu-32 for Mac

**v0.2.0 preview · Apple silicon · Rehearsal and read-only monitoring**

Practice a Sunday mix in a dark native Mac window. **Rehearsal** is a simulator with typed requests and local English push-to-talk. **Qu-32** and **USB audio** are read-only. This build cannot move a real fader or alter a recording path. The [first hardware session](https://github.com/4rkooo/qu32-mac/issues/5) is pending.

[See the sprint board](https://github.com/4rkooo/qu32-mac/issues/12) · [Compact window](docs/images/compact.png) · [FX controls](docs/images/effects.png) · [Synthetic USB meter grid](docs/images/usb-meters.png) · [Desk checklist](docs/07-rehearsal.md)

![Native rehearsal mixer after raising Main Keys for the drummer, using synthetic levels](docs/images/rehearsal.png)

## Build and run

Target an M-series Mac with macOS 13 or newer and Apple Command Line Tools with Swift 5.9 or newer. The tested build path uses the local Swift compiler and system frameworks. It requires no package downloads, paid API or connected mixer.

```sh
Scripts/build.sh
open .build/local/Qu-32.app
```

The build runs the tests, assembles an app, signs it locally and verifies the bundle. This preview has no Developer ID signature or notarization. For a second Mac, build from this branch on that Mac. No venue profile or recording is included.

### Try it in a minute

1. In **Rehearsal**, type “Give the drummer a little more Main Keys” and press Return. The app switches to Mix 2. Channel 4 rises from −10 to −9.5 dB. Select Main LR to check the room at −8 dB.
2. Press **⌘K** to move the same window to the side. Select Mix 2 and click **Undo** to restore −10 dB. Selecting another mix clears short follow-ups. A manual change invalidates older command history.
3. Try “The main keys are too loud” to lower the room by 0.5 dB. Try “I can’t hear the pastor” to check a mute. “Turn down gain 5 dB” asks for the input. Reply “Main Keys” for manual guidance. No gain moves.
4. Use the bank buttons to reach all 32 inputs. Drag a fader or press **+** or **−** for a half-decibel step. Select a mix to edit sends. The separate master belongs to the displayed destination. Channel mutes affect every demo mix. **Reset demo** restores the fixture.

These names and routings are fictional. In this simulator the drummer is on Mix 2, the stream is on Mix 9–10, the Band DCA covers inputs 1–5 and sends are independent of the room faders. The local phrase parser handles a limited vocabulary. It cannot diagnose real routing. Unsupported requests should leave the levels alone.

### Explore the new panels

- **Processing** opens the selected input. Drag the four EQ handles, change the high-pass filter or open Input, Gate and Compressor. A gain request can point to the manual setting. Gain, trim and compression changes stay manual in this preview.
- **FX** shows sends from the selected channel, and returns to the mix selected in Mixer. Return mutes span all destinations. Rehearsal stores control settings only. The graphs are illustrative and no simulated DSP is applied to sound.
- **DCAs** shows four slots. Use a free slot to group inputs. Existing memberships are locked. Try “Mute DCA Choir” after creating Choir. Unmuting a group preserves individual mutes. Reset demo and quit both discard rehearsal groups and edits.
- **Profile** stores a nickname for a numbered input or mix and its observed label. Add an optional USB track and patch note. Save label, export a `.qu32profile` file and review it on another Mac before selecting **Use profile**. **Previous** offers the last saved copy for review. Profiles contain names and notes, so share privately. Matching names cannot prove that the physical patch stayed the same. Verify routing after each connection.
- **Voice** lists eligible microphones. Select a command mic separate from the Qu. Hold the mic button, grant access if prompted, and wait for **Listening** before speaking. You may need to hold again after a system prompt. Release to submit a single final request. The app requires on-device English recognition through macOS. If it is unavailable, type instead. The app has no cloud fallback or API fees. Actual recognition in a noisy room still needs testing.
- **History** displays the latest 40 rehearsal requests and replies in memory. Clear, reset or quit to discard them.

![Illustrative four-band EQ in rehearsal](docs/images/processing.png)

### Optional Codex side window

The [Qu-32 mixer skill](Integrations/Codex/qu32-mixer/SKILL.md) uses the visible command bar with Computer Use. A personal installation is separate from building the Mac app. With the skill available and the preview installed or open, try “In the Qu-32 simulator, give the drummer a little more Main Keys.” If needed, explicitly invoke `$qu32-mixer`. Check the simulator label and the resulting fader. Live adjustments are unavailable. The optional Codex path depends on its own permissions and connectivity. A fresh spoken session still needs validation.

### Bench testing

- **Qu-32** accepts a private or link-local IPv4 address for the rear Network port. Click **Connect** to request desk identity, state, names and meters over TCP. No discovery scan runs. Read requests and connection maintenance are the only outgoing mixer traffic. Dashes mean unknown. Displayed dB values between documented fader points are estimates. Check names, sends and meters against the actual board before relying on them.
- **Signal path** shows the selected mono input’s source, known processing switches, DCA and mute memberships, assignments, taps and levels. Input meters stay post-preamp on every mix page. **Desk check → Copy report** copies counts, firmware and MIDI channel. Unknowns are expected, and a full count alone does not confirm correct routing.
- **USB audio** lists recognized Qu-32 USB inputs with 32 channels at 48 kHz. Select the input and press **Start** to request macOS input access. Peak and RMS readings are computed locally. The app opens no audio output, saves no audio and leaves the system default unchanged. Green dots mark active monitoring. Switching tabs keeps active measurements going. Press **Stop** on the USB tab to end them. Leaving while permission is pending cancels that start.
- **Line check** adds a ten-second peak hold, current peak minus RMS and activity at or above −60 dBFS. HOT means at least three analysis windows reached −1 dBFS in a second. These indicators are starting points for rehearsal. No automatic mix decisions are made. A profile label requires a matching network label, and the USB track still needs an independent line check.
- **Real routing** needs a rehearsal. USB track numbers may differ from mixer inputs. No patches are changed. Run the [hardware test](https://github.com/4rkooo/qu32-mac/issues/5) with Logic recording and playing back, then check coexistence with Mixing Station. Keep real names, network addresses, audio and logs out of Git.

### Reproduce the tests

```sh
Scripts/build.sh
Scripts/test-loopback.sh
Scripts/render.sh
```

The build runs the library, group, FX, window and [isolated-send tests](Bench/README.md) and verifies the app. Use `Scripts/build.sh test` to skip packaging. The loopback test uses a fake desk on 127.0.0.1 and checks all outgoing bytes. Run the third in a graphical Mac session after building to exercise full and compact windows and write synthetic previews to `.build/local/preview/`. The tests use generated signals, simulated permission callbacks and protocol fixtures. They never need the physical desk.

## Product plan

The chapters and scenarios below describe the intended church release. Remaining work includes hardware verification, two-way control, live processing and routing coverage, real-world speech tests, independent Mac handoff and signed distribution.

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
