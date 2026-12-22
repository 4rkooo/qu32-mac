# Isolated monitor send rehearsal

Run from the repository root on an Apple silicon Mac.

```sh
Scripts/build.sh test
Scripts/test-bench.sh
```

The second command builds a separate test executable against the local QuLink library. The app omits this directory. This exercise uses in-memory fixtures only and never opens a network, MIDI or audio device.

Each fixture declares one isolated monitor destination and supplies a fresh Qu-32 state report. The test requires an assigned pre-fader send from an unmuted live input to an unmuted Mix 1–4. All DCA and mute group memberships for the input must be known and clear. It checks the input fader, LR master, destination master and all seven send codes before planning.

One rehearsal permits one raw step in either direction. A difference greater than 0.5 estimated dB fails the test before execution. The [Qu MIDI protocol, pp. 5–6](https://www.allen-heath.com/content/uploads/2023/06/Qu_MIDI_Protocol_V1.9.pdf) defines the send NRPN. QuStream decodes both the baseline and the simulated echo. Only an exact echo and matching snapshot verify the change. A conflicting report, an intervening revision or a one-second simulated timeout ends the exercise without retry.

Real isolation, level calibration, timing, and whether the desk returns an equivalent report still need a physical bench session. Byte-for-byte matching here is a synthetic test condition. It cannot establish real-world echo behavior or confirm that a mix is disconnected from the room, stream or performers.
