import SwiftUI
import QuAudio

struct USBView: View {
    @ObservedObject var model: WindowModel
    @State private var lineCheck = false
    private var pending: Bool { model.audio.pendingUID != nil }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("USB input meters").font(.title2.bold())
                Spacer()
                Text("READ ONLY").font(.system(size:11,weight:.bold,design:.monospaced)).foregroundColor(Color.signal)
            }
            HStack {
                Picker("Device",selection:$model.uid) {
                    if model.audio.devices.isEmpty { Text("No Qu-32 found").tag("") }
                    ForEach(model.audio.devices) { item in Text(item.name).tag(item.uid) }
                }.disabled(pending || model.audio.activeUID != nil)
                Button("Refresh") { model.refreshAudio() }.disabled(pending)
                if model.audio.activeUID != nil || pending {
                    Button("Stop") { model.stopAudio() }
                } else {
                    Button("Start") { model.startAudio() }.disabled(model.uid.isEmpty)
                }
            }
            HStack {
                Text(model.audio.status).foregroundColor(Color.focus)
                Spacer()
                if model.audio.activeUID != nil {
                    Button("Clear peaks") { model.clearPeaks() }
                }
                Toggle("Line check",isOn:$lineCheck).toggleStyle(.switch)
            }
            if lineCheck {
                Text("Hold shows the highest peak in 10 seconds. Crest is peak minus RMS. Orange flags three or more peaks at or above −1 dBFS in one second.")
                    .font(.caption).foregroundColor(Color.gold)
            }
            Text("Verify profile mappings against the USB patch. Levels in dBFS. Monitoring continues across tabs until you press Stop.")
                .font(.caption).foregroundColor(Color.mutedText)
            ScrollView {
                LazyVGrid(columns:[GridItem(.adaptive(minimum:lineCheck ? 275 : 220),spacing:8)],spacing:8) {
                    ForEach(0..<32,id:\.self) { index in
                        meter(index, model.audio.meters.indices.contains(index) ? model.audio.meters[index] : nil)
                    }
                }
            }
        }.padding(18)
    }
    private func meter(_ track:Int, _ reading:TrackMeter?) -> some View {
        let peak = reading?.peakDB ?? -120
        let stats = model.audio.summaries.indices.contains(track) ? model.audio.summaries[track] : nil
        return VStack(spacing:8) {
            HStack {
                Text(String(format:"USB %02d",track+1)).fontWeight(.bold)
                Spacer()
                Text("PK "+show(reading?.peakDB)+"  RMS "+show(reading?.rmsDB)).foregroundColor(Color.mutedText)
            }.font(.system(size:11,design:.monospaced))
            GeometryReader { proxy in
                ZStack(alignment:.leading) {
                    Color.line
                    Rectangle().fill(peak >= 0 ? Color.red : peak > -6 ? Color.gold : Color.signal)
                        .frame(width:proxy.size.width*CGFloat(min(1,max(0,(peak+60)/60))))
                }
            }.frame(height:7).cornerRadius(2)
            if lineCheck {
                HStack {
                    Text("HOLD "+show(stats?.peakHold))
                    Text("CREST "+show(stats?.crest))
                    Spacer(minLength:0)
                    if let stats {
                        Text(stats.repeatedPeaks ? "HOT" : stats.active ? "SIGNAL" : "LOW")
                            .foregroundColor(stats.repeatedPeaks ? Color.gold : stats.active ? Color.signal : Color.mutedText)
                    }
                }.font(.system(size:11,weight:.medium,design:.monospaced))
            }
            if let name = model.usbLabel(track+1) {
                Text("Profile  /  "+name).font(.caption).foregroundColor(Color.focus).lineLimit(1)
                    .frame(maxWidth:.infinity, alignment:.leading)
            }
        }.padding(10).background(Color.panel).cornerRadius(5)
    }
    private func show(_ db:Double?) -> String { db.map { $0 <= -120 ? "−∞" : String(format:"%.1f",$0) } ?? "—" }
}
