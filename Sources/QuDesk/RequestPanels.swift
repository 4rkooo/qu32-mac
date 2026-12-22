import SwiftUI
import QuVoice

struct TalkControl: View {
    @ObservedObject var model: WindowModel
    @ObservedObject var voice: VoiceController
    let narrow: Bool
    @State private var held = false

    var body: some View {
        Group {
            if voice.selectedUID.isEmpty {
                Button { model.show(.voice) } label: { label("Set up voice") }.buttonStyle(.plain)
            } else {
                label(voice.isListening ? "Listening" : "Hold to talk")
                    .gesture(DragGesture(minimumDistance:0).onChanged { _ in
                        guard !held, !voice.isBusy, model.draft.isEmpty else { return }
                        held = true
                        voice.begin()
                    }.onEnded { _ in
                        guard held else { return }
                        held = false
                        voice.end()
                    })
                    .opacity(model.draft.isEmpty ? 1 : 0.4)
                    .help(model.draft.isEmpty ? "Hold to speak, release to send" : "Clear the typed request to speak")
            }
        }.onDisappear { held = false; voice.cancel() }
    }

    private func label(_ title:String) -> some View {
        HStack(spacing:6) {
            Image(systemName:voice.isListening ? "waveform" : "mic.fill")
            if !narrow { Text(title).font(.system(size:12,weight:.semibold)) }
        }.foregroundColor(voice.isListening ? Color.desk : Color.focus)
        .padding(.horizontal,10).frame(height:30)
        .background(voice.isListening ? Color.signal : Color.focus.opacity(0.12))
        .cornerRadius(6).contentShape(Rectangle()).accessibilityLabel(title)
    }
}

struct RequestStatus: View {
    @ObservedObject var model: WindowModel
    @ObservedObject var voice: VoiceController
    @State private var voiceMessage: String?
    var body: some View {
        Text(voice.isBusy ? voice.status : voiceMessage ?? model.notice)
            .onChange(of:voice.status) { value in
                voiceMessage = !voice.isBusy && !voice.selectedUID.isEmpty &&
                    !["Hold to talk", "Voice cancelled"].contains(value) ? value : nil
            }
            .onChange(of:model.notice) { _ in voiceMessage = nil }
            .onChange(of:model.draft) { _ in voiceMessage = nil }
    }
}

struct VoicePanel: View {
    @ObservedObject var voice: VoiceController
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                HStack {
                    Image(systemName:"waveform").font(.title2).foregroundColor(Color.focus)
                    Text("Command microphone").font(.title2.bold())
                    Spacer()
                    Text("ENGLISH  /  LOCAL").font(.caption.monospaced()).foregroundColor(Color.signal)
                }
                VStack(alignment:.leading,spacing:12) {
                    HStack {
                        Picker("Microphone",selection:Binding(get:{voice.selectedUID},set:voice.select)) {
                            Text("Select a microphone").tag("")
                            ForEach(voice.devices) { device in Text(device.name).tag(device.uid) }
                        }.labelsHidden().frame(maxWidth:.infinity)
                        Button("Refresh") { voice.refresh() }
                    }.disabled(voice.isBusy)
                    Text(voice.status).foregroundColor(voice.isListening ? Color.signal : Color.gold)
                }.padding(16).background(Color.panel).cornerRadius(10)
                Text("Hold the mic button below until it says Listening. Speak one command, then release. Allow microphone and speech access on first use. Press Escape to cancel.")
                VStack(alignment:.leading,spacing:9) {
                    Text("TRY IN REHEARSAL").font(.caption.monospaced()).foregroundColor(Color.focus)
                    Text("“The main keys are too loud”")
                    Text("“Give the drummer a little more Main Keys”")
                    Text("“Mute the band”")
                }
                Text("Use a separate microphone. The mixer feed stays separate. If on-device English recognition is unavailable, type a request.").foregroundColor(Color.mutedText)
            }.frame(maxWidth:680,alignment:.leading).padding(20).frame(maxWidth:.infinity)
        }
    }
}

struct HistoryPanel: View {
    @ObservedObject var model: WindowModel
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Command history").font(.title2.bold())
                Spacer()
                Button("Clear history") { model.clearHistory() }.disabled(model.history.isEmpty)
            }
            Text("The last 40 requests stay in memory until reset or quit.").foregroundColor(Color.mutedText)
            ScrollView {
                LazyVStack(alignment:.leading,spacing:7) {
                    if model.history.isEmpty { Text("No rehearsal requests yet.").padding(.vertical,16) }
                    ForEach(model.history) { record in
                        HStack(alignment:.top,spacing:12) {
                            Image(systemName:record.spoken ? "mic.fill" : "keyboard").foregroundColor(Color.focus).frame(width:21)
                            VStack(alignment:.leading,spacing:5) {
                                Text(record.request).font(.headline)
                                Text(record.reply).foregroundColor(Color.mutedText)
                            }
                            Spacer()
                            Text(record.time,style:.time).font(.caption.monospacedDigit()).foregroundColor(Color.mutedText)
                        }.padding(12).background(Color.panel).cornerRadius(7)
                    }
                }
            }
        }.padding(16).frame(maxWidth:860)
    }
}
