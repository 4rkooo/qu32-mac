import SwiftUI
import DeskKit

struct Surface: View {
    @ObservedObject var model: WindowModel
    var resize: () -> Void = {}
    private var state: DeskSelection { model.selection }
    private var demo: Bool { state.permitsEditing }

    var body: some View {
        GeometryReader { frame in
            let narrow = frame.size.width < 800
            VStack(spacing:0) {
                top(narrow)
                if state.mode == .usb {
                    USBView(model:model)
                } else {
                    if !demo { connection(narrow) }
                    navigation(narrow)
                    workspace(frame.size.width, narrow)
                    if demo { commands(narrow) }
                    else if model.panel == .mixer { monitorNote }
                }
            }
            .frame(width:frame.size.width,height:frame.size.height)
            .foregroundColor(.white)
            .background(Color.desk)
            .environment(\.colorScheme,.dark)
        }
    }

    private func navigation(_ narrow: Bool) -> some View {
        HStack(spacing:narrow ? 2 : 6) {
            ForEach(model.panels, id:\.self) { panel in
                let active = model.panel == panel
                Button { model.show(panel) } label: {
                    Text(panel.rawValue)
                        .font(.system(size:narrow ? 12 : 13, weight:.semibold))
                        .foregroundColor(active ? Color.focus : Color.mutedText)
                        .padding(.horizontal,narrow ? 8 : 15).frame(height:30)
                        .background(active ? Color.focus.opacity(0.12) : .clear).cornerRadius(5)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Spacer(minLength:0)
            if !narrow {
                Text(model.profile.name).foregroundColor(Color.mutedText).lineLimit(1)
                Text(demo ? "SIMULATOR" : "READ ONLY")
                    .font(.system(size:11,weight:.bold,design:.monospaced))
                    .foregroundColor(demo ? Color.gold : Color.signal)
                    .padding(.horizontal,10).frame(height:23)
                    .background((demo ? Color.gold : Color.signal).opacity(0.1)).cornerRadius(5)
            }
        }.padding(.horizontal,10).frame(height:40).background(Color.panel.opacity(0.6))
    }

    @ViewBuilder private func workspace(_ width: CGFloat, _ narrow: Bool) -> some View {
        switch model.panel {
        case .mixer:
            destination(narrow)
            channels(width)
            banks(narrow)
        case .processing:
            ProcessingView(processing:Binding(get:{ model.processing },set:model.updateProcessing),
                           channel:state.channel,title:model.strip(state.channel).title,startAtInput:model.startAtInput)
                .id("\(state.channel)-\(model.startAtInput)")
            banks(narrow)
        case .effects:
            FXView(fx:Binding(get:{model.effects},set:model.updateEffects),
                   channel:state.channel,title:model.strip(state.channel).title,mix:state.mix)
            banks(narrow)
        case .groups:
            GroupsView(groups:Binding(get:{ model.groups },set:model.updateGroups), name:{ model.strip($0).title })
        case .profile: ProfileView(model:model)
        case .voice: VoicePanel(voice:model.voice)
        case .history: HistoryPanel(model:model)
        case .path: PathView(model:model)
        case .check: DeskCheckView(model:model)
        }
    }

    private func top(_ narrow: Bool) -> some View {
        HStack(spacing:10) {
            Image(systemName:"slider.vertical.3").font(.system(size:18,weight:.bold)).foregroundColor(Color.focus)
            Text("Qu-32").font(.system(size:19,weight:.bold))
            Spacer()
            HStack(spacing:3) {
                ForEach(Mode.allCases,id:\.self) { mode in
                    Button { model.pick(mode:mode) } label: {
                        let active = (mode == .usb && model.audio.activeUID != nil) ||
                                     (mode == .monitor && model.network.isSynced)
                        Text(mode.rawValue + (active ? " ●" : "")).font(.system(size:12,weight:.semibold))
                            .foregroundColor(active ? Color.signal : state.mode==mode ? .white : Color.mutedText)
                            .padding(.horizontal,narrow ? 9:17).frame(height:29)
                            .background(state.mode==mode ? Color.line : .clear).cornerRadius(5)
                    }.buttonStyle(.plain)
                }
            }.padding(3).background(Color.desk).cornerRadius(7)
            Spacer()
            Button(action:resize) {
                Image(systemName:narrow ? "arrow.up.left.and.arrow.down.right" : "rectangle.righthalf.inset.filled")
                    .font(.system(size:16)).frame(width:30,height:28)
            }.buttonStyle(.plain).help(narrow ? "Expand mixer" : "Open compact side view")
             .accessibilityLabel(narrow ? "Expand mixer" : "Open compact side view")
        }.padding(.horizontal,14).frame(height:54).background(Color.panel)
    }

    private func connection(_ narrow:Bool) -> some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Image(systemName:"network").foregroundColor(Color.focus)
                TextField("Private mixer IP",text:$model.address)
                    .frame(maxWidth:220).textFieldStyle(.roundedBorder)
                    .disabled(model.network.isSynced || model.network.isConnecting)
                    .onSubmit { model.connect() }
                Button(model.network.isSynced || model.network.isConnecting ? "Disconnect" : "Connect") { model.connect() }
                Spacer()
                if let version = model.network.firmware {
                    Text("v"+version).foregroundColor(Color.mutedText)
                }
            }
            Text(model.network.error ?? model.network.status)
                .font(.system(size:12)).foregroundColor(model.network.error == nil ? Color.mutedText : Color.gold)
        }.padding(12).background(Color.panel)
    }

    private func destination(_ narrow:Bool) -> some View {
        let name = model.busName(state.mix)
        return HStack(spacing:8) {
            Circle().fill(demo ? Color.gold : model.network.isSynced ? Color.signal : Color.mutedText).frame(width:7)
            Text(narrow ? (demo ? "SIMULATOR" : "READ ONLY") : "INPUTS").font(.system(size:11,weight:.bold,design:.monospaced))
                .foregroundColor(demo ? Color.gold : Color.signal)
            if !narrow {
                Text(demo ? "Synthetic levels" : "Desk monitoring").font(.caption).foregroundColor(Color.mutedText)
            }
            Spacer()
            if !narrow {
                Text(state.mix == 0 ? "CHANNEL FADERS" : "SENDS ON FADERS")
                    .font(.system(size:11,weight:.medium,design:.monospaced)).foregroundColor(Color.mutedText)
            }
            Text(name.isEmpty ? state.destination : state.destination + " / " + name)
                .font(.system(size:15,weight:.bold)).foregroundColor(Color.focus).lineLimit(1)
        }.padding(.horizontal,15).frame(height:41)
    }

    private func strip(_ n:Int) -> some View {
        ChannelStrip(data:model.strip(n),select:{ if n != 0 { model.focus(n) } },
                     adjust:demo ? { db in model.edit(n,db:db) } : nil,
                     toggle:demo ? { model.mute(n) } : nil)
    }

    private func channels(_ width:CGFloat) -> some View {
        let count = max(3,min(8,Int((width - 108)/85)-1))
        return HStack(spacing:4) {
            ForEach(state.visible(count:count),id:\.self) { n in
                strip(n)
            }
            strip(0).padding(.leading,4)
            VStack(spacing:4) {
                ForEach(DeskSelection.mixes,id:\.self) { bus in
                    Button { model.pick(mix:bus) } label: {
                        VStack(spacing:2) {
                            Text(DeskSelection.title(bus)).font(.system(size:12,weight:.bold))
                            if !model.busName(bus).isEmpty {
                                Text(model.busName(bus)).font(.system(size:11)).lineLimit(1)
                            }
                        }.frame(maxWidth:.infinity,maxHeight:.infinity)
                         .foregroundColor(state.mix==bus ? Color.desk : .white)
                         .background(state.mix==bus ? Color.focus : Color.panel)
                         .cornerRadius(4).contentShape(Rectangle())
                    }.buttonStyle(.plain).help("Show " + DeskSelection.title(bus))
                }
            }.frame(width:width<800 ? 76:94)
        }.padding(.horizontal,8)
    }

    private func banks(_ narrow:Bool) -> some View {
        HStack(spacing:5) {
            Button { model.focus(max(1,state.channel-1)) } label: {
                Image(systemName:"chevron.left").frame(width:26,height:30)
            }.disabled(state.channel == 1).help("Previous input")
            ForEach(0..<4,id:\.self) { b in
                Button { model.focus(b*8+1) } label: {
                    Text("\(b*8+1) – \(b*8+8)").font(.system(size:12,weight:.bold))
                        .frame(maxWidth:.infinity).frame(height:31)
                        .background(b==state.bank ? Color.focus : Color.line)
                        .foregroundColor(b==state.bank ? Color.desk : .white)
                        .cornerRadius(4)
                }.help("Input bank \(b+1)")
            }
            Button { model.focus(min(32,state.channel+1)) } label: {
                Image(systemName:"chevron.right").frame(width:26,height:30)
            }.disabled(state.channel == 32).help("Next input")
            if !narrow {
                Text("CH \(state.channel)  ·  "+model.strip(state.channel).title)
                    .lineLimit(1).frame(width:175).font(.system(size:12,weight:.medium))
                    .foregroundColor(Color.mutedText)
            }
        }.buttonStyle(.plain).padding(8)
    }

    private func commands(_ narrow: Bool) -> some View {
        VStack(alignment:.leading,spacing:8) {
            HStack(spacing:9) {
                TalkControl(model:model, voice:model.voice, narrow:narrow)
                TextField("Type a rehearsal command",text:$model.draft)
                    .textFieldStyle(.plain).font(.system(size:15))
                    .accessibilityLabel("Rehearsal command")
                    .onSubmit { model.ask(model.draft) }
                Menu {
                    ForEach(["Give the drummer a little more Main Keys","The main keys are too loud","I can’t hear the pastor","Turn down gain 5 dB","Mute the band"],id:\.self) { text in
                        Button(text) { model.draft = text }
                    }
                } label: { Image(systemName:"ellipsis.circle") }
                .menuStyle(.borderlessButton).frame(width:34).help("Fill an example command")
                Button { model.ask(model.draft) } label: {
                    Image(systemName:"arrow.up").font(.system(size:13,weight:.heavy))
                        .frame(width:30,height:30).foregroundColor(Color.desk).background(Color.focus).cornerRadius(7)
                }.buttonStyle(.plain).disabled(model.draft.isEmpty).help("Apply in rehearsal").accessibilityLabel("Apply in rehearsal")
            }.padding(7).padding(.leading,6).background(Color.desk).cornerRadius(8)
            if narrow { feedback }
            HStack(spacing:12) {
                if !narrow { feedback }
                Spacer()
                Button("Reset demo") { model.reset() }
                Button("Undo") { model.ask("Undo") }
                Button("Stop") { model.ask("Stop") }.tint(.orange).keyboardShortcut(.escape,modifiers:[])
            }.controlSize(.regular)
        }.padding(12).background(Color.panel)
    }
    private var feedback: some View {
        RequestStatus(model:model,voice:model.voice).font(.system(size:13,weight:.medium)).foregroundColor(Color(rgb:0xb6dcf1))
            .lineLimit(2).fixedSize(horizontal:false,vertical:true).frame(minHeight:25)
    }
    private var monitorNote: some View {
        Text("Read only  ·  Approximate faders. A dash means unknown. Input meters always show post-preamp levels, even on sends.")
            .font(.caption).foregroundColor(Color.mutedText).padding(12).frame(maxWidth:.infinity).background(Color.panel)
    }
}
