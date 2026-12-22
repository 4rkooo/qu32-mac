# First rehearsal checklist

[Overview](../README.md) · [Previous](06-delivery.md)

## First visit to the sound desk

Use this checklist during setup or rehearsal with the engineer. Print a copy to keep your findings. The offline reading copy does not save checkmarks. The first pass is read-only. Existing show files and live recording paths stay untouched. Hardware tests that change levels belong on isolated outputs away from the service.

### Before connecting

- [ ] Note the Mac model, memory, macOS version and the Qu-32 firmware shown by the desk.
- [ ] Record which Mac, network and USB connections Logic and Mixing Station use. Identify any other controllers, stage boxes or MIDI utilities.
- [ ] Verify the church has a current backup of the working setup. Record the active scene and any unsaved changes. Never recall a scene for discovery.
- [ ] Identify the laptop’s command microphone. Confirm its audio and any Mac notifications cannot reach the main speakers.

### First pass with v0.2.0

The physical mixer tab is read-only. Work during soundcheck, outside a service. A failed check is useful evidence. Stop if the existing audio, controller or recording becomes unstable. Close the preview connection and return to the normal setup. Leave the console patch, scenes and firmware alone.

1. **Establish a baseline.** Run a short non-critical Logic recording and playback through the existing USB-B to USB-C connection. Check the project, monitor feeds and stream in their usual configuration.
2. **Connect the desk.** Join the mixer’s local network through its rear Network port and the normal router or switch. Enter the desk’s private IPv4 address in **Qu-32** and select **Connect**. Grant local network access if prompted. Check model, firmware, MIDI channel and sync. No discovery scan or mix writes should occur. On a timeout, verify the address and whether another MIDI controller owns the connection. Leave an active controller alone.
3. **Compare state.** In **Mixer** compare names, mutes and fader positions on CH 1, 16, 17, 24, 25 and 32, then the rest. Compare Main LR, Mix 1–4 and the three stereo mix masters. Confirm meter order using one source at a time. Dashes mean missing or unsupported values. Fader dB values between documented anchors are estimates.
4. **Trace Main Keys.** Select the strip and open **Signal path**. Compare its source, processing switches, assignments, pre/post switches, DCA membership, monitor sends and possible stream paths. Check both sides if stereo. Note differences between the desk and preview. Input meters reflect the preamp even in the sends view. Inspect stereo inputs, FX, groups, downstream matrices, speaker processing and physical output sockets on the desk itself.
5. **Verify USB.** Go to **USB audio**, select the Qu-32 and press **Start**. Grant input access if prompted. Check that Logic still records and plays back without changing device settings. Compare both USB patch pages and verify the actual signal on each used track, especially 17–18. Identify the tap point, including whether it is before or after processing. Use **Line check** and **Clear peaks** between signals. Do not repatch to make the numbers match.
6. **Save evidence.** While USB is still active, go to **Qu-32 → Desk check → Copy report**. The report contains counts, firmware and MIDI channel. Add pass/fail observations for the steps below. Keep screenshots with private channel names, IPs, venue details, audio and profiles out of public issues. Save a confirmed label and optional USB note in **Qu-32 → Profile** only after comparing them at the desk.

### Finish the read-only session

- [ ] Verify connecting, changing views and quitting the preview cause zero desk adjustments. Observe an authorized, routine physical fader move and mute change on an unused, isolated input during setup. Compare updates. Check processor in/out switches only where already being changed. Do not move controls carrying program audio for the test.
- [ ] Compare Logic alone with Logic and the preview running together. Check recording **and** playback. Try both launch orders when the test session is idle. Leave the USB cable connected while Logic is active.
- [ ] Check Mixing Station coexistence separately. Note which app connects first and any timeout or connection loss. Do not force a takeover.
- [ ] Stop USB measurement and confirm meters clear. Disconnect only the preview’s network session. Verify unknown values replace old desk readings. Reconnect and verify fresh values without replaying actions.
- [ ] In **Rehearsal → Voice**, choose a separate command mic, test with internet disconnected and play music at rehearsal level. Verify one response per hold, ambiguity handling and cancellation. Check the command mic stays out of the PA, stream and Logic. Commands can only affect the simulator.
- [ ] Export the profile privately and import it on a second Mac in turn. Check mismatched names are flagged. Switching laptops must never recall a fader or scene. Repeat the Logic check.
- [ ] Record any failed or missing observations under [#5](https://github.com/4rkooo/qu32-mac/issues/5) using counts and anonymized descriptions only. Stop here for v0.2.0.

### Future two-way acceptance tests

Run these only after the read-only session passes and a subsequent build supports the requested feature. Use an isolated destination with the engineer present. The first two-way trial is a single monitor send with readback and a manual override test.

- [ ] Test the monitor example and a peak-control request with a musician playing. Request a 5 dB preamp reduction with Logic recording, idle and closed. Repeat for digital trim. Each time the app must show guidance and send no gain or trim change.
- [ ] Request compression on a source that feeds the stream, on an isolated input and on an input with unknown routing. Only the verified isolated path may move automatically.
- [ ] Verify that changing a room level never silently changes the livestream or monitors. Test a DCA fader and DCA mute separately on an isolated group.
- [ ] Test that adding a group cannot overwrite any occupied DCA. Test named channel and DCA mute, master mute refusal and ambiguous group names.
- [ ] Say “turn it down” with no current target. Check that the app asks a question and changes nothing.
- [ ] Interrupt an adjustment from the physical surface. Test Stop, Undo, cable loss, reconnect, a changed channel name and a different scene.
- [ ] Complete the one-time language downloads. Disconnect internet access while keeping the private mixer network working. Verify speech, language understanding, USB measurements and manual controls.
- [ ] Test microphone and local network permission denial and recovery. macOS can require [microphone access for an interface](https://support.apple.com/en-ie/102071) and [local network permission](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy).
- [ ] With Codex access configured, start a fresh voice conversation outside the project with the mixer closed. Request a small Main Keys change in the drummer’s monitor. Verify a single side window opens, syncs, adjusts once and stays visible. Check that the command mic and replies stay out of Logic, the stream and the PA.
- [ ] Check both dark mixer layouts from the sound desk in service lighting. Verify that the active mix, selected strip, meter values and mute states stay clear when the window narrows. Switch views without changing the selected mix or sending any adjustment.
- [ ] Repeat with the mixer already running. Test “a little more,” Undo, Stop, a physical override, an ambiguous target and a manual-only gain request. Verify one app instance and no duplicate writes.
- [ ] Ask “What would happen if I muted the band?” Confirm no change. Test denied app access, a disconnected desk and a delayed response. No request should run later on reconnect.
- [ ] Export the profile and repeat the handoff with a second Mac. Confirm the app never restores old levels. Check recording and playback again after changing laptops.

### What to write down locally

Complete this table on the Mac at rehearsal with the real patch. Keep the filled-in copy out of Git. Recheck it after scene changes or physical repatching.

| Item | Evidence to collect |
|---|---|
| Main Keys | Channel numbers, source type, physical patch, stereo relationship, USB track, compressor and output paths. |
| Room | Main LR, any groups or matrices, output sockets and any separate front fills or subs. |
| Livestream | Actual feed, tap point, encoder or receiving app, whether it follows the room fader and whether individual send levels are available. |
| Monitors | For each programmed mix, name, owner or shared listeners, physical outputs, pre/post settings and linked channels. |
| Effects | What each processor does, send or insert, returns and destinations. Identify echo separately from loudspeaker delay. |
| DCA 1–4 | Existing name, members, overlaps, level and mute state. Note which are truly free and which should remain unchanged. |
| Logic | Recording inputs, direct-out settings, playback output numbers, Qu USB selections and confirmation that gain and trim always remain manual. |

---

[Overview](../README.md) · [Previous](06-delivery.md)
