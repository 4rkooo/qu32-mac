import SwiftUI
import DeskKit
import MixCore

private extension RehearsalFX.Unit {
    var number: String { "FX \(rawValue + 1)" }
    var name: String { ["Hall", "Plate", "Delay", "Chorus"][rawValue] }
    var tint: Color { [.focus, .gold, .signal, Color(rgb: 0xe69cfa)][rawValue] }
    var parameter: String { ["Decay", "Decay", "Time", "Depth"][rawValue] }
    var step: Double { self == .hall || self == .plate ? 0.1 : 1 }

    func format(_ value: Double) -> String {
        switch self {
        case .hall, .plate: return String(format: "%.1f s", value)
        case .delay: return "\(Int(value)) ms"
        case .chorus: return "\(Int(value))%"
        }
    }
}

/// Rehearsal only. The shared FX return mute is separate from each destination fader.
struct FXView: View {
    @Binding var fx: RehearsalFX
    let channel: Int
    let title: String
    let mix: Int

    var body: some View {
        GeometryReader { proxy in
            let narrow = proxy.size.width < 830
            let minimum: CGFloat = narrow ? 306 : 320
            if proxy.size.height < minimum {
                ScrollView { rack(narrow).frame(height: minimum) }
            } else {
                rack(narrow)
            }
        }
    }

    private func rack(_ narrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Text(String(format: "CH %02d", channel)).foregroundColor(Color.focus)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                Text(title).lineLimit(1).font(.system(size: 16, weight: .bold))
                Image(systemName: "arrow.right").font(.caption).foregroundColor(Color.mutedText)
                Text(DeskSelection.title(mix)).foregroundColor(Color.focus).font(.headline)
                Spacer(minLength: 0)
                Text("FX SIMULATOR").foregroundColor(Color.gold)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
            }
            let layout = narrow ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                ForEach(RehearsalFX.Unit.allCases, id: \.self) { unit in
                    processor(unit, narrow)
                }
            }
            Text(narrow ? "Select a mix in Mixer. Mutes affect all mixes. No audio processing."
                        : "Return mutes affect all mixes. Select a different destination in Mixer. These simulated effects do not process audio.")
                .font(.system(size: 12)).foregroundColor(Color.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(narrow ? 9 : 12)
    }

    private func processor(_ unit: RehearsalFX.Unit, _ narrow: Bool) -> some View {
        let layout = narrow ? AnyLayout(HStackLayout(spacing: 9)) : AnyLayout(VStackLayout(spacing: 9))
        let caption = narrow ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                             : AnyLayout(HStackLayout(spacing: 8))
        let control = fx.control(unit)
        let muted = fx.muted(unit)
        return layout {
            caption {
                Text(unit.number).font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(unit.tint)
                Text(unit.name).font(.system(size: narrow ? 13 : 17, weight: .bold))
            }.frame(width: narrow ? 51 : nil, alignment: .leading)
             .frame(maxWidth: narrow ? nil : .infinity, alignment: .leading)
            if !narrow {
                FXShape(unit: unit, control: control)
                    .background(Color.desk).cornerRadius(5).accessibilityHidden(true)
            }
            level(unit, send: true, compact: narrow)
            controlRow(label: unit.parameter, value: unit.format(control), color: unit.tint) {
                Slider(value: Binding(get: { fx.control(unit) }, set: { value in
                    let stepped = (value / unit.step).rounded() * unit.step
                    fx.setControl(stepped, unit: unit)
                }), in: unit.range)
                    .accessibilityLabel("\(unit.name) \(unit.parameter)")
                    .accessibilityValue(unit.format(control))
            }
            level(unit, send: false, compact: narrow)
            Button {
                fx.setMuted(!muted, unit: unit)
            } label: {
                let action = muted ? "UNMUTE" : "MUTE"
                Text(narrow ? action : "\(action) RETURN")
                    .font(.system(size: narrow ? 11 : 12, weight: .bold))
                    .frame(width: narrow ? 64 : nil, height: 30)
                    .frame(maxWidth: narrow ? nil : .infinity)
                    .background(muted ? Color(rgb: 0xc12b42) : Color.line).cornerRadius(4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(muted ? "Unmute" : "Mute") \(unit.name) return in every mix")
            .help("Affects this FX return in every mix")
        }
        .padding(narrow ? 8 : 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.panel).cornerRadius(7)
    }

    private func level(_ unit: RehearsalFX.Unit, send: Bool, compact: Bool) -> some View {
        let label = send ? "Send" : "Return"
        let destination = send ? title : DeskSelection.title(mix)
        let db = send ? fx.send(unit, channel: channel) : fx.returnLevel(unit, mix: mix)
        let value = db.isFinite ? Fader.text(db) + " dB" : "Off"
        let position = Binding<Double>(get: {
            Fader.position(send ? fx.send(unit, channel: channel) : fx.returnLevel(unit, mix: mix))
        }, set: { position in
            let level = Fader.db(at: position)
            if send { fx.setSend(level, unit: unit, channel: channel) }
            else { fx.setReturn(level, unit: unit, mix: mix) }
        })
        return controlRow(label: compact ? label : "\(label) · \(destination)", value: value, color: unit.tint) {
            Slider(value: position, in: 0...1)
                .accessibilityLabel("\(unit.name) \(label) · \(destination)")
                .accessibilityValue(value)
        }
    }

    private func controlRow(label: String, value: String, color: Color,
                            @ViewBuilder slider: () -> some View) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 3) {
                Text(label).foregroundColor(Color.mutedText).lineLimit(1)
                Spacer(minLength: 0)
                Text(value).monospacedDigit().foregroundColor(color).fixedSize()
            }
            .font(.system(size: 11, weight: .semibold))
            slider().tint(color).controlSize(.small)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Illustrative shapes track the parameter, never a captured waveform.
private struct FXShape: View {
    let unit: RehearsalFX.Unit
    let control: Double

    var body: some View {
        Canvas { context, size in
            let width = size.width
            let height = size.height
            for division in 1...7 {
                let tick = CGRect(x: width * Double(division) / 8, y: 0, width: 1, height: height)
                context.fill(Path(tick), with: .color(.line.opacity(0.6)))
            }
            var line = Path()
            for i in 0...240 {
                let time = Double(i) / 240
                let value: Double
                switch unit {
                case .hall, .plate:
                    value = 0.9 - 0.8 * exp(-time * 8 / control)
                case .delay:
                    let repeatNumber = (time * 2400 / control).rounded()
                    let pulse = abs(time - repeatNumber * control / 2400) < 0.008
                    value = pulse ? 0.9 - 0.8 * pow(0.7, repeatNumber) : 0.9
                case .chorus:
                    value = 0.5 + 0.4 * control / 100 * sin(6 * .pi * time)
                }
                let point = CGPoint(x: width * time, y: height * value)
                if i == 0 { line.move(to: point) } else { line.addLine(to: point) }
            }
            context.stroke(line, with: .color(unit.tint), lineWidth: 2)
        }
    }
}
