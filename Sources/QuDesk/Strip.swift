import SwiftUI
import DeskKit

extension Color {
    init(rgb n: Int) {
        self.init(.sRGB, red: Double(n >> 16 & 255)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }
    static let desk = Color(rgb:0x0d1014), panel = Color(rgb:0x1a1f26), line = Color(rgb:0x343b46)
    static let mutedText = Color(rgb:0xabb6c6), focus = Color(rgb:0x66ccff), signal = Color(rgb:0x64e19d)
    static let gold = Color(rgb:0xffc56e)
}

struct StripData {
    let channel: Int
    let title: String
    let db: Double?
    let muted: Bool?
    let peak: Double?
    var selected = false
    var demo = true
    var mix = 0
    var master: Bool { channel == 0 }
    var label: String { master ? "MASTER" : String(format:"CH %02d",channel) }
    var tint: Color {
        if master || selected { return .focus }
        if !demo { return Color(rgb:0xb8cadc) }
        return Color(rgb:[0xffaa66,0xffaa66,0xc49afe,0x65c8fc,0x70d8b2,0xf49cc0,0xf49cc0,0xeaca83][(channel-1)%8])
    }
}

struct LevelRail: View {
    let db: Double?
    let peak: Double?
    let selected: Bool
    let onSet: ((Double)->Void)?

    var body: some View {
        GeometryReader { geo in
            let h: CGFloat = max(1,geo.size.height - 38)
            let w = geo.size.width
            let middle = w * 0.5
            let cap = min(34,w*0.34)
            let marks: [Double] = [10,5,0,-5,-10,-15,-20,-30,-40,-50]
            ZStack(alignment:.topLeading) {
                Canvas { c,size in
                    let pos: (Double)->CGFloat = { 19+h*CGFloat(1-Fader.position($0)) }
                    func fill(_ rect: CGRect,_ color: Color) {
                        c.fill(Path(rect),with:.color(color))
                    }
                    fill(CGRect(x:middle-3,y:18,width:6,height:h+2),.desk)
                    if let db {
                        fill(CGRect(x:middle-1,y:pos(db),width:2,height:max(0,19+h-pos(db))),selected ? Color.focus : Color.mutedText.opacity(0.5))
                    }
                    for tick in 0...30 {
                        let y=pos(Double(10-tick))
                        let width: CGFloat = tick%5 == 0 ? 9 : 4
                        for x in [middle-4-width,middle+4] {
                            fill(CGRect(x:x,y:y,width:width,height:1),tick%5==0 ? Color.mutedText.opacity(0.78) : .line)
                        }
                    }
                    for tick in marks {
                        let value = String(Int(tick))
                        let t = Text(value).font(.system(size:w<75 ? 9:10, weight:.medium,design:.monospaced)).foregroundColor(tick==0 ? Color.white : Color.mutedText)
                        c.draw(t,at:CGPoint(x:w-5,y:pos(tick)),anchor:.trailing)
                    }
                    c.draw(Text("∞").foregroundColor(Color.mutedText).font(.caption),at:CGPoint(x:w-5,y:h+19),anchor:.trailing)
                    let segments = max(16,Int(h/5))
                    for i in 0..<segments {
                        let f = Double(i+1)/Double(segments)
                        let active = (peak ?? -120) >= -60 + 60*f
                        let color: Color = f>0.94 ? .red : f>0.77 ? .yellow : .signal
                        let step = h/CGFloat(segments)
                        fill(CGRect(x:0.12*w,y:19+h-CGFloat(i+1)*step,width:max(5,w*0.095),height:step-1),active ? color : color.opacity(0.093))
                    }
                }
                if let db {
                    RoundedRectangle(cornerRadius:4)
                        .fill(LinearGradient(colors:(selected ? [Color.focus, Color(rgb:0x20729b), .focus, Color(rgb:0x206789), .focus] :
                            [Color(rgb:0xf0f4f7), Color(rgb:0x778391), Color(rgb:0xdae3eb), Color(rgb:0x737d8a), Color(rgb:0xc4d0dd)]),startPoint:.top,endPoint:.bottom))
                        .frame(width:cap,height:34)
                        .overlay(Rectangle().fill(Color.desk).frame(height:3))
                        .shadow(color:.black.opacity(0.6),radius:3,y:2)
                        .position(x:middle,y:19+h*CGFloat(1-Fader.position(db)))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { point in
                onSet?(Fader.db(at:1.0-Double((point.location.y-19)/h)))
            })
        }
    }
}

struct ChannelStrip: View {
    let data: StripData
    var select: () -> Void
    var adjust: ((Double)->Void)?
    var toggle: (() -> Void)?
    private var tint: Color { data.tint }
    private var header: some View {
            Button(action:select) {
                VStack(spacing:3) {
                    Text(data.label).font(.system(size:10,weight:.bold,design:.monospaced))
                    Text(data.title).font(.system(size:14,weight:.bold)).lineLimit(1).minimumScaleFactor(0.68)
                }
                .padding(.horizontal,3).frame(maxWidth:.infinity).frame(height:48)
                .foregroundColor(Color.desk).background(tint).contentShape(Rectangle())
            }.buttonStyle(.plain)
    }
    private var muteButton: some View {
            Button { toggle?() } label: {
                Text(data.muted == true ? "MUTED" : data.muted == false ? "MUTE" : "—")
                    .font(.system(size:11,weight:.bold)).tracking(0.8)
                    .frame(maxWidth:.infinity).frame(height:30)
                    .background(data.muted == true ? Color(rgb:0xc12b42) : Color.line)
                    .cornerRadius(4)
            }.buttonStyle(.plain).disabled(toggle==nil).padding(.horizontal,7).padding(.vertical,10)
             .accessibilityLabel("Mute " + data.title)
             .help(data.master ? "Master mute" : "Channel mute affects all destinations")
    }
    @ViewBuilder private var rail: some View {
            Text(Fader.text(data.db)).font(.system(size:17,weight:.semibold,design:.monospaced))
                .foregroundColor(data.selected ? Color.focus : Color.white)
            LevelRail(db:data.db,peak:data.peak,selected:data.selected,onSet:adjust)
                .padding(.horizontal,1).padding(.vertical,4)
                .accessibilityElement(children:.ignore).accessibilityLabel(data.title + " fader")
                .accessibilityValue(Fader.text(data.db)+" dB")
                .accessibilityAdjustableAction { direction in
                    if let db = data.db { adjust?(min(10,max(-60,db+(direction == .increment ? 0.5 : -0.5)))) }
                }
    }
    private func stepButton(up: Bool) -> some View {
        let step: Double = up ? 0.5 : -0.5
        let name = data.title + (up ? " up" : " down") + " half a decibel"
        return Button {
            guard let db = data.db else { return }
            adjust?(min(10, max(-60, db + step)))
        } label: {
            Image(systemName: up ? "plus" : "minus")
                .font(.system(size:11,weight:.bold)).frame(maxWidth:.infinity).frame(height:26)
                .background(Color.line).cornerRadius(4)
        }.buttonStyle(.plain).help(name).accessibilityLabel(Text(name))
    }
    @ViewBuilder private var nudges: some View {
        if adjust != nil {
            HStack(spacing:3) { stepButton(up:false); stepButton(up:true) }.padding(.horizontal,6)
        }
    }
    var body: some View {
        VStack(spacing:0) {
            header
            muteButton
            rail
            nudges
            Text(data.master ? "MASTER" : data.selected ? "SELECTED" : data.mix==0 ? "LR" : "SEND")
                .font(.system(size:10,weight:.semibold,design:.monospaced))
                .foregroundColor(data.selected ? Color.focus : Color.mutedText).frame(height:30)
        }.background(data.selected ? Color(rgb:0x123246) : data.master ? Color(rgb:0x262d38) : Color.panel)
         .clipShape(RoundedRectangle(cornerRadius:5))
         .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(data.selected ? Color.focus : Color.clear,lineWidth:2))
    }
}
