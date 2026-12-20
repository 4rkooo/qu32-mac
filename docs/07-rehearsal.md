# First rehearsal checklist

[Overview](../README.md) · [Previous](06-delivery.md)

## First visit to the sound desk

Use this checklist during setup or rehearsal with the engineer. Print a copy to keep your findings. The offline reading copy does not save checkmarks. The first pass is read-only. Existing show files and live recording paths stay untouched. Hardware tests that change levels belong on isolated outputs away from the service.

### Before connecting

- [ ] Note the Mac model, memory, macOS version and the Qu-32 firmware shown by the desk.
- [ ] Record which Mac, network and USB connections Logic and Mixing Station use. Identify any other controllers, stage boxes or MIDI utilities.
- [ ] Verify the church has a current backup of the working setup. Record the active scene and any unsaved changes. Never recall a scene for discovery.
- [ ] Identify the laptop’s command microphone. Confirm its audio and any Mac notifications cannot reach the main speakers.

### Read and compare

- [ ] Check the model, firmware, mixer address, MIDI channel and completed initial sync. Confirm that connecting changed no control.
- [ ] Compare inputs 1, 16, 17, 24, 25 and 32, stereo channels, mix masters, groups, effects and main output against the desk. Then verify the remaining channels.
- [ ] Identify Main Keys, including both sides if stereo. Check its input source, processing, mute groups and which sends follow the room fader.
- [ ] Match each programmed mix to its physical destination. Trace the sub feed, reverb and delay paths separately. Record any processing outside the Qu-32.
- [ ] Check USB Audio tracks 1–18 and 19–32, especially 17–18. Identify the tap point and compare a brief signal on each used channel against the app and Logic.
- [ ] Verify that moving a physical fader, adjusting a compressor and changing a mute are reflected accurately in the app.

### Rehearse away from the service

- [ ] Compare Logic alone with Logic and the assistant running together. Test starting and closing each app in both orders.
- [ ] Test Mixing Station coexistence separately. If another app owns the connection, verify that the new app explains the conflict and leaves it untouched.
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
