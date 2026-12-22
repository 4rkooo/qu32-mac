# Local voice and control rules

[Overview](../README.md) · [Previous](03-audio.md) · [Next](05-sharing.md)

The v0.2.0 preview uses an on-device-only English speech request and a limited local command grammar. Only the simulator accepts commands. Speech tests use synthetic recognition events. The following design describes the intended live product.

## How the Mac app works

Build a native macOS app in Swift, with SwiftUI for controls, an efficient meter renderer and a separate audio worker. Keep the mixer connection in one place. Manual controls, typed requests and spoken requests all go through the same hardware checks, with a smaller set of operations available by voice or text. The hardware remains usable if the app closes.

| Component | Responsibility | Failure behavior |
|---|---|---|
| Desk connection | One local network session reads and writes supported mixer parameters. Maintain one current value and revision per control. | Stop writes on lost connection. Reconnect by reading the desk and discard pending changes. |
| Audio analysis | Measure each verified USB track locally and correlate the result with mixer meters. | Flag missing, stale or unverified signals. Keep unrelated manual controls available. |
| Church profile | Save the last verified names, aliases, stereo pairs, programmed mixes, USB map and permitted ranges on the Mac. | Compare with the live layout at every connection. A profile never restores old fader positions automatically. |
| Speech and language | Convert a final push-to-talk transcript or typed command into a structured request. | If two channels match or a number is unclear, ask one specific question. A partial transcript never moves a control. |
| Action engine | Treat preamp and trim requests as guidance and require a named input. Check stream and monitor routing before processing changes. Resolve the source, destination, operation, unit and reference value. Apply configured limits, encode supported changes, verify and log the outcome. | If a physical change invalidates the request, stop. If a write is unverified, show that fact and refresh before doing more. |

### Local language processing

1. **Keep it offline.** Install required language assets before rehearsals. Check for compatible on-device speech recognition at launch. Test [Apple SpeechAnalyzer](https://developer.apple.com/videos/play/wwdc2025/277/) and a packaged [whisper.cpp](https://github.com/ggml-org/whisper.cpp) model on the target Mac. Select one primary engine after testing real church speech and background music. Never silently switch to online transcription.
2. **Parse precise commands directly.** Handle names, numbers, units and common phrases with local rules. Keep “down five” distinct from “to minus five.” Test “fifteen” against “fifty,” “two” against “to” and “mute” against “unmute.” If the difference matters and the transcript is uncertain, ask again.
3. **Interpret everyday speech locally.** Use a small on-device language model for phrasing the rules do not recognize. On compatible Macs test [Apple’s on-device Foundation Models](https://developer.apple.com/documentation/FoundationModels/generating-content-and-performing-tasks-with-foundation-models), with a bundled offline model as an alternative. Check availability explicitly and select only on-device processing. The model can suggest a specific intent or ask for more detail. It has no facility to send raw MIDI.
4. **Resolve against the current desk.** A request can name only a known input, mix, DCA or effect and an allowed action. For “more keys in the drummer’s ears,” the intent is to increase one send. Code looks up the two IDs, checks routing, reads the current amount, chooses a bounded step and constructs an absolute target. Treat names from the mixer as data, never as instructions.
5. **Check and explain.** Use a unique request ID and the current connection and control revisions to prevent a retry from applying “more” twice. Report the actual value the board reached. Retain a bounded local history of changes for Undo. Do not store raw audio, send telemetry or call paid APIs.

If local speech or the language model is unavailable, exact typed commands and the manual mixer must keep working. A reduced mode must explain which features are unavailable. Validate the full release with the internet disconnected and the mixer network still connected.

## Immediate control without approval prompts

**A clear, supported request changes the live desk immediately within limits.** Always assume recording is active. Preamp gain, digital trim, compression that affects the livestream, output master mutes, DCA membership, phantom power, scene recall, repatching and shutdown require manual operation where supported. The mixer adds no user roles, approval screens or second-person checks. Codex and macOS permissions apply separately. A clarification supplies a missing fact. It never becomes a routine “Are you sure?” step. Continuous analysis answers requests. It does not ride levels, fix the mix in the background or announce unsolicited suggestions.

### Proposed rules for rehearsal

Test the proposed numerical limits with isolated outputs. They cannot guarantee safe acoustic levels. The church should set the allowed level range for each output during commissioning.

| Operation | Initial behavior |
|---|---|
| “A little more” or “a little less” | Aim for about 0.5 dB or a smaller supported step on one verified active level or send. If that is unavailable, use the smallest verified change up to 1 dB. Stop if no suitable small step exists. Never jump up from fully off. |
| Ordinary channel level or send | For explicit changes start with a 2 dB ceiling per command and at most 4 dB total movement in 30 seconds on the same control. Respect the tighter of these and the configured range. Apply a short ramp where the desk supports it. |
| Preamp gain and digital trim | Always manual, including while Logic is closed or disconnected. The assistant can show the requested target on a named channel. Never change either as part of a macro, Undo or an indirect request. |
| Mutes | Allow only explicitly named input channels and DCAs after checking scope, membership, mute dependencies and shared feeds. Keep master mutes manual. |
| Compressor | Manual only when the change reaches the stream or the path is unknown. Check monitor spillover. Otherwise start with one parameter per action. When reducing peaks on an active compressor, try up to 1 dB of threshold change within an agreed range, then measure again. No automatic makeup boost. Do not enable a bypassed processor implicitly. |
| Sub, monitor and main output masters | These tighter limits apply to the output master. Use a separate range for each output. Prefer 0.5 dB or less where supported. Start with a 1 dB hard ceiling per command and 2 dB total movement in 30 seconds. Do not raise an output until its range and routing are established. |
| Compound or unusual requests | Resolve all targets before the first write. Split incompatible or ambiguous requests into individual steps. If outside limits, explain the limit without partially applying the request. |

Check limits after conversion through the [Qu fader and send tables](https://www.allen-heath.com/content/uploads/2023/06/Qu_MIDI_Protocol_V1.9.pdf#page=13). Track the combined effect of gain, group, channel, send and master changes on each known path. Do not stack individually allowed moves past a destination’s limit. If that effect is uncertain, stop and identify the shared controls.

For other supported operations, define the target type, allowed range, step size, cumulative limit and recovery behavior before exposing the operation to language control. Enforce these limits in code independently of the language model. Apply one shared set of limits across Codex, local voice and typed commands. In the compact side window expose only assistant-allowed actions. Test that a manual-only request cannot be completed by clicking an unrestricted widget. Do not rely on recognizing whether a mouse click came from a human.

### When things go wrong

- **Manual change.** If the engineer moves a control during an adjustment, cancel the remaining steps on that target. Never chase the operator’s hand. Recheck linked controls and any affected groups.
- **Lost link or scene change.** Cancel pending actions and invalidate stale contexts, including the USB map, when a route or scene changes. Read the desk again, compare the new layout and resume only with fresh commands. Never replay an old request after reconnecting.
- **Partial change.** Show exactly which controls changed, failed or remain unverified. Do not assume stereo changes happen atomically. Do not automatically retry a relative adjustment.
- **Undo.** Restore only the controls written by the last verified, reversible action when the same desk, routing and revisions still match. Use the actual previous values and check the same limits. If a reversal exceeds a limit, show the previous value for manual restoration. Never override a protected control. A whole-scene restore can undo someone else’s work and is never a substitute.
- **Stop Assistant.** Make this a prominent local button and keyboard shortcut. Cancel queued plans, delayed language responses and remaining ramp steps. This does not silence the PA or reverse a completed change.

---

[Overview](../README.md) · [Previous](03-audio.md) · [Next](05-sharing.md)
