import SwiftUI
import DeskKit
import QuLink

struct PathView: View {
    @ObservedObject var model:WindowModel
    private var ch:Int { model.selection.channel }
    private var path:QuInputPath {
        model.network.isSynced ? model.network.paths[ch] ?? QuInputPath() : QuInputPath()
    }
    private func flag(_ value:Bool?) -> String { value.map { $0 ? "On" : "Off" } ?? "—" }
    private func group(_ slots:[Int:Bool]) -> String {
        (1...4).map { n in slots[n].map { $0 ? "\(n)" : "·" } ?? "?" }.joined(separator:" ")
    }
    private func cell(_ name:String, _ value:String) -> some View {
        HStack {
            Text(name).foregroundColor(Color.mutedText)
            Spacer()
            Text(value).foregroundColor(value == "On" ? Color.signal : .white).monospacedDigit()
        }.padding(9).background(Color.panel).cornerRadius(5)
    }
    private func level(_ value:Double?) -> String { value.map(Fader.text) ?? "—" }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Text("Signal path").font(.title2.bold())
                    Spacer()
                    Picker("Input",selection:Binding(get:{ch},set:model.focus)) {
                        ForEach(1...32,id:\.self) { id in Text("CH \(id)   "+model.strip(id).title).tag(id) }
                    }.labelsHidden().frame(maxWidth:245)
                }
                Text("Read only  ·  Dashes and question marks indicate missing data.").foregroundColor(Color.mutedText)
                LazyVGrid(columns:[GridItem(.adaptive(minimum:194),spacing:6)],spacing:6) {
                    cell("Source",path.source ?? "—")
                    cell("Local 48 V",path.source == "Local" ? flag(path.localPhantom) : "—")
                    cell("Polarity invert",flag(path.polarity))
                    cell("HPF",flag(path.hpf))
                    cell("Gate",flag(path.gate))
                    cell("PEQ",flag(path.peq))
                    cell("Compressor",flag(path.compressor))
                    cell("Delay",flag(path.delay))
                    cell("DCA",group(path.dca))
                    cell("Mute groups",group(path.muteGroups))
                    if model.network.isSynced {
                        cell("Preamp",level(model.network.meters[ch]))
                        cell("Post comp",level(model.network.postCompressorMeters[ch]))
                    }
                }
                Grid(alignment:.leading,horizontalSpacing:16,verticalSpacing:7) {
                    GridRow {
                        Text("Destination").frame(maxWidth:.infinity,alignment:.leading)
                        Text("Assigned")
                        Text("Tap")
                        Text("Est. dB")
                    }.foregroundColor(Color.focus)
                    ForEach(DeskSelection.mixes,id:\.self) { mix in
                        GridRow {
                            Text(DeskSelection.title(mix)+"   "+model.busName(mix)).lineLimit(1)
                            Text(flag(path.assigned[mix]))
                            Text(mix == 0 ? "LR" : path.preFader[mix].map { $0 ? "Pre" : "Post" } ?? "—")
                            Text(level(model.network.isSynced ? (mix == 0 ? model.network.faders[ch] : model.network.sends[mix]?[ch]) : nil))
                        }
                    }
                }.monospacedDigit().padding(12).background(Color.panel).cornerRadius(8)
                Text("Verify downstream matrix, FX and stream routing on the console.").foregroundColor(Color.gold)
            }.frame(maxWidth:860).padding(16).frame(maxWidth:.infinity)
        }
    }
}

struct DeskCheckView: View {
    @ObservedObject var model:WindowModel
    @State private var copied = false
    var body: some View {
        let report = model.report
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                HStack {
                    Text("Read-only desk check").font(.title2.bold())
                    Spacer()
                    Button(copied ? "Copied" : "Copy report") {
                        let pasteboard = NSPasteboard.general
                        pasteboard.clearContents()
                        copied = pasteboard.setString(report.text,forType:.string)
                    }
                }
                Text(report.synced ? "Sync received   /   Firmware \(report.firmware)   /   MIDI \(report.midi)" :
                        "Connect to the Qu-32 network above, then start USB audio to check the input tracks.")
                    .foregroundColor(report.synced ? Color.signal : Color.gold)
                VStack(spacing:12) {
                    ForEach(report.rows.indices,id:\.self) { i in
                        let row = report.rows[i]
                        HStack {
                            Text(row.0).frame(width:158,alignment:.leading)
                            ProgressView(value:Double(row.1),total:Double(row.2)).tint(row.1 == row.2 ? Color.signal : Color.focus)
                            Text("\(row.1) / \(row.2)").font(.body.monospacedDigit()).frame(width:83,alignment:.trailing)
                        }
                    }
                }.padding(16).background(Color.panel).cornerRadius(8)
                Text("Unconfirmed profile labels   /   \(report.conflicts.count)").font(.headline)
                ForEach(report.conflicts,id:\.self) { Text($0).foregroundColor(Color.gold) }
                Text("The copied report includes counts, firmware and MIDI channel. Names, IP addresses and commands stay private.").foregroundColor(Color.mutedText)
                Text("Compare a known input and monitor send with the console. Check Logic recording and playback separately.").foregroundColor(Color.focus)
            }.frame(maxWidth:780,alignment:.leading).padding(16).frame(maxWidth:.infinity)
        }.onChange(of:report.text) { _ in copied = false }
    }
}
