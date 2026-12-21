# Delivery and version control

[Overview](../README.md) · [Previous](05-sharing.md) · [Next](07-rehearsal.md)

## Build sequence and release tests

Prioritize direct control and individual USB analysis together. Start the language work against a simulated board while hardware coverage is being measured. Only the final rollout is intended for use during a service.

| Stage | Deliverable | Evidence required to move on |
|---|---|---|
| 1 · Bench setup | A local simulator, a read-only connection to the Qu-32 and a multichannel USB level display. | Identify the right desk, compare all input banks, capture names and meter blocks, document gaps and confirm no mix changes on connect. |
| 2 · Hardware and audio | Live desk state, USB track map, local audio measurements and a saved church profile. | Check each patched track with real signal. Check how manual gain moves and isolated compression changes appear on the relevant meters. Preserve Logic’s existing workflow. |
| 3 · Manual mixer | Channel banks, mix selection, sends, faders, mute and pan, then processing, effects, groups, matrices and masters. | Real faders and app controls agree in both directions. Test one isolated input and one isolated mix first. Track unsupported or one-way controls explicitly. |
| 4 · Assistant | Local text parser, plain-language interpretation, push-to-talk, history, Stop and Undo. Add the visible side window and optional Codex skill. | Run the built-in church command tests with no internet. Separately test a fresh Codex Voice conversation with the mixer closed and then already open. A volunteer and the engineer can both complete the Main Keys test. Ambiguous requests never change the console. |
| 5 · Coverage | Screen and function inventory for every control the desk exposes, with tests for each allowed operation. | For each feature record read, write, feedback, effect on other paths, language support and reversibility. Publish remaining gaps with a physical desk workaround. |
| 6 · Rehearsal and pilot | Signed Mac build, setup guide, troubleshooting and a known-good configuration. | Complete a full rehearsal under realistic load, deliberately test failure recovery off-air, then pilot a service with the physical board available. |

### Acceptance tests

- **Accuracy.** Build a labeled set of at least 100 spoken and typed requests, including paraphrases, similar names, difficult numbers, corrections, negation and background singing. Target at least 95% correct execution of clear in-scope requests. Require zero wrong-target writes and zero writes on ambiguous, canceled or out-of-range cases in the release suite. Investigate every failure.
- **Responsiveness.** On the oldest supported Mac, aim for 95% of manual moves to appear in the app within 150 ms on wired Ethernet. Target a first response within two seconds of releasing push-to-talk for common commands. Record the time to verified completion separately. Measure with Logic and all available USB tracks active.
- **Reliability.** Run for the length of a service or two hours, whichever is longer. Check for audio dropouts, missed updates, stalled meters, lost network sessions, memory growth and accidental commands. Compare with a baseline using Logic alone.
- **Recovery.** During an isolated bench test, pull the control cable, interrupt USB, recall a scene from the board and change a target by hand during a command. Verify that no delayed action overrides a newer decision. Reconnects must cause zero mixer writes until a new action.
- **Usability.** Ask a volunteer to solve one monitor request, identify why a microphone cannot be heard and reverse a change. They should need no channel numbers or engineering vocabulary beyond the names the church actually uses.

All targets above are proposed test criteria. No hardware compatibility, timing or recognition result has been measured yet.

## Development and version control

The private [4rkooo/qu32-mac repository](https://github.com/4rkooo/qu32-mac) tracks the [preview build](../README.md) and [sprint issues](https://github.com/4rkooo/qu32-mac/issues/12). Keep the main branch runnable. Give each change a focused branch, a small commit history and a pull request with the relevant tests. Keep local church data out of source control.

- **Planned repository contents.** Native Mac app, mixer protocol module, audio analyzer, language and command engine, simulator, synthetic fixtures, profile schema, coverage table, setup guide and release notes.
- **Local only.** Recordings, real channel lists, church profiles, Logic projects, transcripts, logs, network details, signing credentials and private keys. Use fake names and synthetic audio in tests. Keep model weights out of normal Git history and pin the allowed distribution versions.
- **Parallel work.** Agree first on the data types for mixer state, signal measurements, user intent and execution results. One contributor can build the protocol and simulator, another can handle Core Audio and analysis, and another can develop the mixer interface and voice workflow. Only the designated hardware test session sends changes to the desk.
- **Every change.** Build for Apple silicon. Run automated tests for protocol conversion, state synchronization, routing and protected operations. Test duplicate commands, stale values, Undo and profile migration. Run real-time audio tests on a Mac separately from simulated tests.
- **Releases.** Tag reproducible builds, document supported firmware and macOS versions, package licensed model assets and publish the installer with checksums and release notes. Keep the previous working release available. Save a profile backup before migrating its format.

Proposed milestones are **v0.1** for read-only state and USB analysis, **v0.2** for two-way mixer controls, **v0.3** for offline voice, language and the optional Codex side window, **v0.4** for full coverage review and Mac handoff, then **v1.0** after the rehearsal tests pass. Version labels describe future builds.

---

[Overview](../README.md) · [Previous](05-sharing.md) · [Next](07-rehearsal.md)
