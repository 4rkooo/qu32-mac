# Desk discovery and coverage

[Overview](../README.md) · [Previous](01-mixer.md) · [Next](03-audio.md)

## What the app can learn when you plug in

Start by **reading the running desk**. Connecting must never load a preset, move a fader, rename a channel, or disturb a recording. Show which mixer answered, when the last update arrived, what was read, and which facts need a person.

| What the operator wants to know | How the app finds out | When incomplete |
|---|---|---|
| “Is this my Qu-32?” | Contact the chosen mixer using the rear Network port. Check the model, reported firmware and mixing MIDI channel. Confirm the venue and desk if several match. | Show connection help. No control of an unidentified desk. |
| “Where are the controls set?” | Request the current state. Track received faders, mutes, sends, assignments, group information and processing controls by parameter. Compare coverage with the physical desk. | Show missing or stale values as unknown. A finished transfer does not prove every setting arrived. |
| “What is plugged into channel 7?” | Read its name and reported source, then compare with a saved input list and the live meter. | A label such as “VOX” and an active meter do not identify the singer or prove that a cable is connected. Offer a guided mic check. |
| “Where does that sound go?” | Combine reported assignments, pre/post settings, groups and mute states with confirmed output names and patching. | Verify monitor, room, stream and recording destinations with the operator. Flag shared feeds. |
| “What else is on the desk?” | Check reported stage-box input sockets. Inventory stereo links, output and USB patching, FX configuration, scene contents, safes, libraries and user settings against the actual firmware and available interface. | Treat each unverified item as a gap. Never recall scenes to inspect them during a show. |
| “Does it sound good?” | Meters show signal levels. A person in the room, an approved audio feed or a measurement microphone supplies different evidence. | Ask what the listener hears and where. A healthy meter cannot establish clarity or room acoustics. |

The app will distinguish **read from desk**, **confirmed by operator**, **suggested**, **unknown** and **stale**. A suggestion can prompt a question. It cannot authorize a change. Save friendly aliases separately from mixer channel names. Recheck them after a scene change, re-patch or reconnect. A cable swap can be invisible to software.

### Connection decision

- **Automatic setup** — Connect the Qu-32 Network port and laptop to the same private wired network. A direct cable can work with compatible IP settings. Reuse a verified address when possible, offer a mixer address entry field, and test automatic discovery separately. Keep the dSNAKE stage-box connection in place.
- **USB-B** — Useful for audio and supported MIDI control. Allen & Heath’s [Qu support discussion](https://forums.allen-heath.com/t/midi-control-from-windows-program/10856/2) identifies Get System State as TCP-only. USB alone cannot be the basis for promising a full starting snapshot. Keep relative adjustments disabled when the starting value is unknown.
- **Shared control** — The [Qu firmware notes](https://www.allen-heath.com/content/uploads/2025/11/Release-Notes-Qu-firmware-V1.99.pdf#page=1) distinguish the single TCP MIDI connection from Qu-Pad and Qu-You app connections. Test every existing controller together. If the MIDI connection is occupied, explain the conflict and leave it alone.

### First engineering test

Use the [Qu MIDI protocol for firmware V1.9 and later](https://www.allen-heath.com/content/uploads/2023/06/Qu_MIDI_Protocol_V1.9.pdf#page=10) as the starting specification. Confirm the installed feature version first. For direct control, maintain one TCP MIDI session on port 51325 with active sensing. Request system state, check the Qu-32 model ID (3), use the returned MIDI channel, parse parameter messages through End Sync, then request names and meters separately. Check all 32 mono inputs, including 25–32, and stereo inputs, returns, mixes, groups, matrices and masters. The meter blocks are not in simple numerical order.

Keep a coverage table by firmware and connection. For each control, record whether it is present at startup, updates after a physical move, accepts a write and can be checked afterward. Measure how the mixer handles a command sent by the app. Do not assume it echoes the command. A successful network send alone earns the status **sent, unverified**. Test a fresh state request as a fallback and measure its cost. Block repeated relative changes until the result is known.

Use the [Qu reference guide](https://www.allen-heath.com/content/uploads/2023/06/Qu-Mixer-Reference-Guide-AP9372_10.pdf) to check routing, stereo links, group behavior and pre/post-fader sends. For example, a channel fader can also affect a stream fed after that fader. If someone says “in the room only” and the stream follows the same fader, explain the conflict and leave both unchanged.

## What “full control” means

The end goal is every remotely accessible Qu-32 function, including functions a volunteer might never need. No feature counts as finished until the app records what it can read, change and verify on the actual firmware. Keep every hardware-only function visible in a coverage report with a short explanation of where to find it on the physical desk.

| Control family | Intended behavior | Key test |
|---|---|---|
| Inputs, stereo sources, returns and masters | Faders, mutes, pan, selection and meters, with manual and natural-language control where supported. | Distinguish a channel mute from an active group mute. Verify real faders and stereo behavior. |
| Programmed mixes and routing | Sends, pre/post status, assignments, groups, DCAs, mute groups, matrices, monitors and subs. | Distinguish a send from a master. Test each programmed mix and every linked destination. |
| Input and output processing | Preamps, trim, polarity, filters, gates, EQ, compression and delay. | Verify units, source type, bypass state and the actual level at each available meter point. |
| Effects | Send and return levels, routing and exposed parameters such as delay timing. | Identify which processor is loaded. Do not promise editing of every effect or preset from the public protocol. |
| Protected desk functions | Preamp gain, digital trim, stream-affecting compression, phantom power, output master mutes, DCA assignments, scene recall, repatching and shutdown are **manual only**. Use deliberate on-screen controls if supported. Otherwise point to the desk. | Reject spoken and typed attempts, including indirect requests. Test manual workflows separately on an isolated setup. |
| Remaining desk features | Inventory libraries, scene storage, safes, stereo linking, soft keys, monitor/solo functions, talkback, recording, system and maintenance settings. | Document which are accessible through supported interfaces. Do not infer remote support from the presence of a hardware button. |

The [Qu protocol](https://www.allen-heath.com/content/uploads/2023/06/Qu_MIDI_Protocol_V1.9.pdf) distinguishes two-way controls from reports such as dSNAKE input patch and group mode that travel from the desk only. It lists scene recall, which does not provide a way to read every stored scene. Investigate supported extensions for gaps. Never simulate control of an unavailable feature.

### Logic and Mixing Station on the same Mac

**Logic must retain recording and playback.** Preserve its interface selection, sample rate, buffer, track assignments, playback returns, MIDI control setup and monitoring. Open only required audio inputs in the new app. Measure performance with a representative project recording and playing at the same time. Confirm that the command mic never appears on the stream or recording. Compare the result against [Logic’s audio interface setup](https://support.apple.com/guide/logicpro/connect-an-audio-interface-lgcpebe92ce0/10.7/mac/11.0).

**Mixing Station is optional.** Start and stop it in both orders during a controlled test. Check whether both apps can see changes in real time on the church’s firmware. If they compete for the same TCP MIDI slot, keep the existing connection intact and offer a clean handoff to standalone control. Evaluate the [Mixing Station desktop API](https://mixingstation.app/ms-docs/use-cases/apis/) only as an optional coexistence path. Never rely on it for the independent Mac build.

---

[Overview](../README.md) · [Previous](01-mixer.md) · [Next](03-audio.md)
