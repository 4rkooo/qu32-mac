# Mac installation and handoff

[Overview](../README.md) · [Previous](04-control.md) · [Next](06-delivery.md)

## One church profile, independent Macs

Each engineer gets the same installable Mac app and a portable church profile. Only one Mac needs to be connected at a time. These requirements apply to the standalone app. No cloud account, paid inference service, shared server or permanently running church computer is required.

### Current preview

The v0.2.0 editor transfers a versioned Qu-32 label map, optional USB numbers and notes. Import compares the current labels, flags conflicts and requires an explicit choice to replace local metadata. Saved labels never authorize a live action. Use the controls in **Qu-32 → Profile** with an identified desk for real labels. Rehearsal labels belong to a fictional layout. The broader handoff below is the release target.

### Handoff between engineers

1. On the first Mac, export a versioned profile after a successful rehearsal. Include the desk model, layout checks, friendly names, programmed mix assignments, stereo pairs, USB track notes, operating limits and custom channel banks.
2. Keep device-specific microphone choices, permission grants, command history, recordings, current fader values, pending actions and Undo history out of the file. Keep the Logic project separate. Importing the profile must never recall a scene or write to the board.
3. On the next Mac, open the app and import the profile. Check the file format, show differences from any existing local profile, reject invalid ranges and preserve a local backup. A profile cannot expand the app’s maximum limits.
4. Run the microphone, local network and offline language checks. For optional Codex operation, set up the skill and app permissions separately on each Mac. These permissions never travel with the profile. Connect the desk, read fresh settings and compare them with the imported mappings. Ask only about discrepancies. Keep the last verified profile available for comparison.
5. At handoff, close the previous control session and stop recording or playback at a planned break before changing cables. The new engineer opens a fresh session. If a mapping changed, export a new profile version for the next person.

**Acceptance test** — A second engineer receives the app and profile on another M-series Mac with no development tools. They complete first-run downloads, disconnect from the internet, recognize the church’s nicknames, operate the same desk and complete the monitor test. Verify the app never applies old mix values or depends on the first Mac.

### Distribution and costs

Target Apple silicon starting with M1. Determine the minimum supported macOS version by testing the speech engine, local model and audio stack on an entry-level M1 and a newer Mac. Include a lightweight offline model option with redistribution rights if system models are unavailable. Test memory pressure with Logic running. Do not claim support for every M-series configuration before testing.

Deliver a Developer ID–signed, [notarized Mac disk image](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) with its ticket attached, licensed offline assets, a setup guide and the separate church profile. Allow a one-time model download at setup on each Mac. Verify the downloaded files, show readiness for offline use and test with internet disabled before the first rehearsal. Never require a model download or login during a service. Keep the last tested version available for rollback and avoid updates during a session.

There are no model API charges in this design. Distribution may involve [Apple Developer Program membership](https://developer.apple.com/help/account/membership/program-enrollment/). An eligible nonprofit can investigate [Apple’s fee waiver](https://developer.apple.com/help/account/membership/fee-waivers). Check membership requirements and asset licenses before distribution.

---

[Overview](../README.md) · [Previous](04-control.md) · [Next](06-delivery.md)
