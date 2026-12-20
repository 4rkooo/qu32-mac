# USB audio analysis

[Overview](../README.md) · [Previous](02-hardware.md) · [Next](04-control.md)

## Listening to the individual channels from day one

Give the Mac three distinct inputs. **Ethernet** tells it what the mixer is doing. **USB-B to USB-C** lets it measure audio. **The Mac or headset microphone** captures the operator’s request only while push-to-talk is held. Audio on stage, in a sermon or in a backing track is never a command source.

### Establish the USB map

- Use [Core Audio](https://developer.apple.com/library/archive/technotes/tn2091/) to open the Qu as an input device. Verify the actual stream format. The Qu-32 provides up to 32 sends to the computer at 48 kHz, 24-bit. Analyze incoming audio without returning a copy to the mixer. Leave system audio outputs and playback routing alone.
- Inspect both pages of **Setup → I/O Patch → USB Audio** on the desk at commissioning. Compare the reported settings with the desk and a short, one-source-at-a-time line check. Record the USB track, physical or digital source, mono or stereo pairing and point in the signal chain. Show unresolved tracks clearly.
- The [Qu reference guide, USB Audio patching](https://www.allen-heath.com/content/uploads/2023/06/Qu-Mixer-Reference-Guide-AP9372_10.pdf) describes a shared USB and Qu-Drive patch. Factory tracks 17–18 carry the main stereo mix. If they stay that way, at most 30 other USB tracks are available for individual signals. A stereo instrument can use two. Never assume USB track 17 is channel 17 or automatically repatch a recording feed.
- The [Qu Classic USB audio guide](https://support.allen-heath.com/hc/en-gb/articles/4402943975569-Qu-Classic-Qu-Drive-USB-Audio) explains that the default insert send is just after the preamp. A direct output can use a later tap. Label each feed **before processing**, **after processing** with the exact stage, or **unknown**. If the feed is pre-compressor, judge the compressor using the desk’s gain-reduction and post-compressor meters plus a listening check. The raw track may remain unchanged after a successful adjustment.

### Measure what the signal can tell us

Compute short-window peaks, average energy, peak-to-average difference, activity, sustained near-clipping, and changes over time. Use per-source baselines established during soundcheck. Treat silence as “no recent evidence.” A loud transient and a part consistently too far forward call for different actions. There is no single target level that makes every instrument sound balanced.

For Main Keys, compare a quiet passage and a loud phrase against the same channel’s recent history. Check whether the compressor is working, how much it reduces peaks and which destinations hear it. If there is no useful playing sample, ask for a few notes. Keep two separate results in the log — whether the control moved and whether the musical problem improved.

A USB track alone cannot tell us how it sounds in the back pew, how loud the room is in sound-pressure units or whether the congregation understands the speech. Keep the listener in the conversation. Room-microphone analysis would be a separate feature.

### Keep the audio path independent

Do only the minimum buffer transfer in the audio callback. Run analysis, UI updates and any language requests separately so a stalled service cannot block audio capture. Keep a short rolling buffer in memory and discard it. Save no raw church audio by default. If the USB cable is lost, mark measurements unavailable, stop sound-dependent decisions, and keep verified network controls usable. Never substitute the command microphone for a missing musical feed.

### Keep the two Logic paths separate

| Direction | Verify before use |
|---|---|
| Mixer → Logic and local analysis | Note the freely patched USB sends, insert or direct-out tap, follow-fader and follow-mute settings, and track trims. A preamp move changes a recording fed from that preamp even if Logic’s settings never change. |
| Logic → mixer | Trace the project’s output numbers, the global USB-B source selection and the per-channel source selection. The Qu-32 maps the 32 returns to the matching mono inputs when USB-B is selected. A playback return is not a local mic preamp. |

See Allen & Heath’s [DAW routing guide](https://support.allen-heath.com/hc/en-gb/articles/4403019846033-Qu-Classic-How-do-I-route-audio-to-and-from-my-Qu-mixer-and-a-DAW). Verify both directions independently. Keep transport control and the adjacent DAW MIDI channel out of the desk control path. Do not request exclusive audio access or alter Logic’s buffer. Bind both capture devices by identity. If a device changes, cancel the current command and require a known source before listening again.

---

[Overview](../README.md) · [Previous](02-hardware.md) · [Next](04-control.md)
