import Foundation
import QuLink
import QuAudio
import MixCore

/// A shareable count-only diagnostic. Names, locations, addresses, levels and
/// operator requests never appear in the exported text.
struct DeskReport {
    let synced: Bool
    let firmware: String
    let midi: String
    let inputCount: Int
    let missingLabels: Int
    let usbTracks: Int
    let sources: Int
    let sends: Int
    let assignments: Int
    let taps: Int
    let meters: Int
    let conflicts: [String]

    init(snapshot: QuSnapshot, audio: AudioSnapshot, profile: ChurchProfile) {
        synced = snapshot.isSynced
        let state = snapshot.isSynced ? snapshot : QuSnapshot()
        firmware = state.firmware ?? "Unknown"
        midi = state.midiChannel.map(String.init) ?? "Unknown"
        inputCount = state.rawFaders.count
        missingLabels = 32 - state.names.values.filter { !$0.isEmpty }.count
        meters = state.meters.count
        usbTracks = audio.activeUID == nil ? 0 : audio.meters.count
        sources = state.paths.values.compactMap(\.source).count
        sends = state.paths.values.reduce(0) { $0 + $1.sendCodes.count }
        assignments = state.paths.values.reduce(0) { $0 + $1.assigned.count }
        taps = state.paths.values.reduce(0) { $0 + $1.preFader.count }
        conflicts = profile.mismatches(inputNames: state.names, mixNames: state.masterNames)
    }

    var rows: [(String,Int,Int)] {
        [("Input faders",inputCount,32), ("Named inputs",32-missingLabels,32),
         ("Input sources",sources,32), ("Send levels",sends,224),
         ("LR and mix assignments",assignments,256), ("Pre/post switches",taps,224),
         ("Input meters",meters,32), ("USB track meters",usbTracks,32)]
    }

    var text: String {
        var lines = ["Qu-32 • Read-only check", "Desk sync   " + (synced ? "Received" : "Unavailable"),
                     "Firmware   " + firmware, "MIDI channel   " + midi]
        lines += rows.map { "\($0.0)   \($0.1) / \($0.2)" }
        lines.append("Unconfirmed profile labels   \(conflicts.count)")
        lines.append("Counts describe data received. Verify routing, audio and Logic separately.")
        return lines.joined(separator:"\n")
    }
}
