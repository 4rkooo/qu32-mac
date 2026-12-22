import SwiftUI
import DeskKit

private extension EQBand {
    var tag: String { ["LF", "LM", "HM", "HF"][rawValue] }
    var color: Color { [.gold, .signal, .focus, Color(rgb: 0xe69cfa)][rawValue] }
}

/// Edits one simulated input. No controls in this panel address a physical desk.
struct ProcessingView: View {
    @Binding var processing: InputProcessing
    let channel: Int
    let title: String
    private enum Section: String, CaseIterable {
        case input = "Input", gate = "Gate", eq = "EQ", compressor = "Compressor"
    }
    @State private var section: Section
    @State private var selectedBand = EQBand.lowMid

    init(processing: Binding<InputProcessing>, channel: Int, title: String, startAtInput: Bool = false) {
        _processing = processing
        self.channel = channel
        self.title = title
        _section = State(initialValue: startAtInput ? .input : .eq)
    }

    private var channelHeader: some View {
        HStack(spacing: 10) {
            Text(String(format: "CH %02d", channel)).foregroundColor(Color.focus)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
            Text(title).lineLimit(1).font(.system(size: 17, weight: .bold))
            Spacer(minLength: 4)
            Text("MANUAL  ·  SIMULATOR").foregroundColor(Color.gold)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
        }
    }

    private var tabs: some View {
        HStack(spacing: 4) {
            ForEach(Section.allCases, id: \.self) { tab in
                let active = section == tab
                Button { section = tab } label: {
                    Text(tab.rawValue).font(.system(size: 12, weight: .semibold))
                        .foregroundColor(active ? Color.desk : .white)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .background(active ? Color.focus : Color.line).cornerRadius(5)
                }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let narrow = proxy.size.width < 780
            let floor: CGFloat = narrow ? 344 : 304
            if proxy.size.height < floor {
                ScrollView { panel(narrow).frame(height: floor) }
            } else {
                panel(narrow)
            }
        }
    }

    private func panel(_ narrow: Bool) -> some View {
        VStack(spacing: 8) {
            if narrow {
                channelHeader
                tabs
            } else {
                HStack(spacing: 20) {
                    channelHeader
                    tabs.frame(width: 410)
                }
            }
            switch section {
            case .input: input(narrow)
            case .eq: equalizer(narrow)
            case .gate: dynamics(narrow, gate: true)
            case .compressor: dynamics(narrow, gate: false)
            }
        }
        .padding(12)
    }

    private func input(_ narrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Input stage").font(.headline)
                Spacer()
                Toggle("Invert polarity", isOn: $processing.polarityInverted).toggleStyle(.switch)
            }
            Text("Gain and trim are always manual to protect recording levels.")
                .font(.system(size: 12)).foregroundColor(Color.mutedText)
            Spacer(minLength: 0)
            inputControl("Preamp gain", $processing.preampGain, processing.$preampGain, .gain, 1, .gold)
            Spacer(minLength: 0)
            inputControl("Digital trim", $processing.digitalTrim, processing.$digitalTrim, .gain, 0.5, .focus)
            Spacer(minLength: 0)
            inputControl("Pan", $processing.pan, processing.$pan, .pan, 1, .signal)
            Spacer(minLength: 0)
            Button("Center pan") { processing.pan = 0 }.disabled(processing.pan == 0)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(narrow ? 12 : 20).background(Color.panel).cornerRadius(8)
    }

    private func inputControl(_ label: String, _ value: Binding<Double>, _ range: ClosedRange<Double>,
                              _ units: Units, _ step: Double, _ color: Color) -> some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 4) {
                knob(label, value, range, units, step: step, color: color)
                Canvas { c, size in
                    let divisions = units == .pan ? 8 : units == .gain && range.upperBound == 60 ? 5 : 6
                    for i in 0...divisions {
                        let position = Double(i)/Double(divisions)
                        let mark = range.lowerBound + position*(range.upperBound-range.lowerBound)
                        let caption = units == .pan ? units.format(mark) : String(format: "%+.0f", mark)
                        let x = 7 + position*(size.width-14)
                        c.fill(Path(CGRect(x: x, y: 0, width: 1, height: 6)), with: .color(.line))
                        let text = Text(caption).font(.system(size: 10, design: .monospaced))
                            .foregroundColor(Color.mutedText)
                        let align: UnitPoint = i == 0 ? .leading : i == divisions ? .trailing : .center
                        c.draw(text, at: CGPoint(x: x, y: 16), anchor: align)
                    }
                }.frame(height: 23).accessibilityHidden(true)
            }
            knob(label, value, range, units, step: step, color: color)
        }
    }

    private var bandControls: some View {
        HStack(spacing: 4) {
            ForEach(EQBand.allCases, id: \.self) { band in
                let active = selectedBand == band
                Button { selectedBand = band } label: {
                    Text(band.tag).font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(active ? .desk : band.color)
                        .frame(width: 34, height: 26)
                        .background(active ? band.color : Color.line).cornerRadius(4)
                }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }

    private func equalizer(_ narrow: Bool) -> some View {
        let filter = processing[selectedBand]
        let accent = selectedBand.color
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                Toggle("HPF", isOn: $processing.highPassEnabled)
                knob("Cutoff", $processing.highPassHz, processing.$highPassHz, .hz, step: 1, compact: true)
                    .frame(maxWidth: narrow ? 214 : 280)
                Spacer(minLength: 2)
                if !narrow { Text("Drag a band to shape the EQ").font(.caption).foregroundColor(Color.mutedText) }
                Toggle("PEQ", isOn: $processing.eqEnabled)
            }.toggleStyle(.switch).controlSize(.small).padding(.horizontal, 6)
            ResponsePlot(settings: $processing, band: $selectedBand)
                .background(Color.panel).cornerRadius(7)
            VStack(spacing: 6) {
                HStack {
                    bandControls
                    Spacer()
                    Text(narrow ? "Bell" : "Bell filter").font(.caption).foregroundColor(Color.mutedText)
                    Button("Reset " + selectedBand.tag) { processing[selectedBand] = InputProcessing()[selectedBand] }
                }
                HStack(spacing: narrow ? 10 : 22) {
                    knob("Freq", $processing[selectedBand].frequency, filter.$frequency, .hz, step: 1, color: accent)
                    knob("Gain", $processing[selectedBand].gain, filter.$gain, .gain, step: 0.5, color: accent)
                    knob("Width", $processing[selectedBand].width, filter.$width, .width, step: 0.01, color: accent)
                }
            }.padding(10).background(Color.panel).cornerRadius(7)
        }
    }

    private func dynamics(_ narrow: Bool, gate: Bool) -> some View {
        let enabled = gate ? $processing.gateEnabled : $processing.compressorEnabled
        let threshold = gate ? $processing.gateThreshold : $processing.compressorThreshold
        let thresholdRange = gate ? processing.$gateThreshold : processing.$compressorThreshold
        let color: Color = gate ? .signal : .focus
        return VStack(spacing: 8) {
            HStack {
                Toggle(gate ? "Gate" : "Compressor", isOn: enabled).toggleStyle(.switch).controlSize(.small)
                Spacer()
                Text(enabled.wrappedValue ? "IN" : "BYPASSED").font(.subheadline.bold())
                    .foregroundColor(enabled.wrappedValue ? color : .mutedText)
                Text("·  Input → Output (dBu)").font(.caption).foregroundColor(Color.mutedText)
            }.padding(.horizontal, 6)
            TransferPlot(settings: processing, gate: gate, color: color)
                .background(Color.panel).cornerRadius(7)
            VStack(spacing: 6) {
                HStack(spacing: narrow ? 10 : 22) {
                    knob("Threshold", threshold, thresholdRange, .level, step: 1, color: color)
                    if gate {
                        knob("Depth", $processing.gateDepth, processing.$gateDepth, .depth, step: 1, color: color)
                    } else {
                        knob("Ratio", $processing.compressorRatio, processing.$compressorRatio, .ratio, step: 0.1)
                    }
                }
                HStack(spacing: narrow ? 10 : 22) {
                    if gate {
                        knob("Attack", $processing.gateAttack, processing.$gateAttack, .time, step: 0.05, color: color)
                        knob("Hold", $processing.gateHold, processing.$gateHold, .time, step: 1, color: color)
                        knob("Release", $processing.gateRelease, processing.$gateRelease, .time, step: 1, color: color)
                    } else {
                        knob("Attack", $processing.compressorAttack, processing.$compressorAttack, .time, step: 0.1)
                        knob("Release", $processing.compressorRelease, processing.$compressorRelease, .time, step: 1)
                        knob("Makeup", $processing.makeupGain, processing.$makeupGain, .gain, step: 0.5)
                    }
                }
            }.padding(10).background(Color.panel).cornerRadius(7)
        }
    }

    private enum Units {
        case hz, width, gain, time, pan, ratio, depth, level

        func format(_ value: Double) -> String {
            switch self {
            case .hz: return value < 1000 ? String(format: "%.0f Hz", value) : String(format: "%.2f kHz", value/1000)
            case .width: return String(format: "%.2f oct", value)
            case .gain: return String(format: "%+.1f dB", value)
            case .time:
                if value < 1 { return String(format: "%.0f µs", value * 1000) }
                if value >= 1000 { return String(format: "%.2f s", value / 1000) }
                return String(format: "%g ms", value)
            case .pan: return value == 0 ? "Center" : String(format: "%@ %.0f", value < 0 ? "L" : "R", abs(value))
            case .ratio: return String(format: "%.1f:1", value)
            case .depth: return String(format: "%.0f dB", value)
            case .level: return String(format: "%+.0f dBu", value)
            }
        }
    }

    private func knob(_ label: String, _ value: Binding<Double>, _ range: ClosedRange<Double>,
                      _ units: Units, step: Double, color: Color = .focus, compact: Bool = false) -> some View {
        let log = units == .hz || units == .time
        let limits = log ? log10(range.lowerBound)...log10(range.upperBound) : range
        let slider = Binding<Double>(
            get: { log ? log10(value.wrappedValue) : value.wrappedValue },
            set: { position in
                let raw = log ? pow(10, position) : position
                value.wrappedValue = (raw / step).rounded() * step
            })
        let text = Text(units.format(value.wrappedValue)).lineLimit(1).minimumScaleFactor(0.8)
            .font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundColor(color)
        return VStack(spacing: 3) {
            if !compact {
                HStack {
                    Text(label).lineLimit(1).font(.system(size: 12, weight: .medium))
                    Spacer(minLength: 2)
                    text
                }
            }
            HStack {
                Slider(value: slider, in: limits).tint(color).controlSize(.small)
                    .accessibilityLabel(label).accessibilityValue(units.format(value.wrappedValue))
                if compact { text.frame(width: 70, alignment: .trailing) }
            }
        }.frame(maxWidth: .infinity)
    }
}

private struct PlotArea {
    let width: CGFloat
    let height: CGFloat
    let low: Double
    let high: Double
    init(_ size: CGSize, low: Double, high: Double) {
        width = max(1, size.width - 68)
        height = max(1, size.height - 45)
        self.low = low
        self.high = high
    }
    func x(_ unit: Double) -> CGFloat { 42 + width * unit }
    func y(_ db: Double) -> CGFloat { 16 + height * min(1, max(0, (high - db) / (high - low))) }

    func grid(_ c: inout GraphicsContext, labels: [(Double, String)], levels: [Int]) {
        func caption(_ text: String) -> Text {
            Text(text).font(.system(size: 10, design: .monospaced)).foregroundColor(Color.mutedText)
        }
        for (unit, label) in labels {
            c.fill(Path(CGRect(x: x(unit), y: y(high), width: 1, height: height)), with: .color(.line))
            c.draw(caption(label), at: CGPoint(x: x(unit), y: y(low) + 14))
        }
        for level in levels {
            let pos = y(Double(level))
            c.fill(Path(CGRect(x: x(0), y: pos, width: width, height: 1)),
                   with: .color(level == 0 ? Color.mutedText.opacity(0.65) : .line))
            c.draw(caption(String(level)), at: CGPoint(x: x(0)-8, y: pos), anchor: .trailing)
        }
    }

    func trace(_ c: inout GraphicsContext, color: Color, baseline: Double? = nil,
               at unit: (Double) -> Double) {
        var path = Path()
        let steps = 512
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let point = CGPoint(x: x(t), y: y(unit(t)))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        c.stroke(path, with: .color(color), lineWidth: 2)
        if let baseline {
            path.addLine(to: CGPoint(x: x(1), y: y(baseline)))
            path.addLine(to: CGPoint(x: x(0), y: y(baseline)))
            path.closeSubpath()
            c.fill(path, with: .color(color.opacity(0.15)))
        }
    }
}

private struct ResponsePlot: View {
    @Binding var settings: InputProcessing
    @Binding var band: EQBand

    var body: some View {
        GeometryReader { geo in
            let area = PlotArea(geo.size, low: -18, high: 18)
            ZStack(alignment: .topLeading) {
                Canvas { c, _ in
                    let marks: [(Double, String)] = [(20,"20"), (50,"50"), (100,"100"), (200,"200"),
                        (500,"500"), (1000,"1k"), (2000,"2k"), (5000,"5k"), (10000,"10k"), (20000,"20k")]
                    area.grid(&c, labels: marks.map { (log10($0.0 / 20) / 3, $0.1) },
                              levels: area.height < 130 ? [-18,-9,0,9,18] : [-18,-12,-6,0,6,12,18])
                    area.trace(&c, color: .focus, baseline: 0) { settings.responseDB(at: 20 * pow(1000, $0)) }
                }
                .accessibilityHidden(true)
                ForEach(EQBand.allCases, id: \.self) { index in
                    let selected = band == index
                    let filter = settings[index]
                    Text(index.tag).font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(Color.desk).frame(width: 24, height: 24)
                        .background(index.color).clipShape(Circle())
                        .overlay(Circle().strokeBorder(selected ? Color.white : .clear, lineWidth: 2))
                        .opacity(settings.eqEnabled ? 1 : 0.45)
                        .contentShape(Circle())
                        .onTapGesture { band = index }
                        .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .named("EQ"))
                            .onChanged { event in
                                band = index
                                let x = min(1, max(0, (event.location.x - area.x(0)) / area.width))
                                let y = (event.location.y - area.y(0)) / area.height
                                var edited = settings[index]
                                edited.frequency = (20 * pow(1000, x)).rounded()
                                edited.gain = (-72 * y).rounded() / 2
                                settings[index] = edited
                            })
                        .position(x: area.x(log10(filter.frequency / 20) / 3), y: area.y(filter.gain))
                        .zIndex(selected ? 1 : 0)
                        .accessibilityHidden(true)
                }
            }.coordinateSpace(name: "EQ")
        }
    }
}

private struct TransferPlot: View {
    let settings: InputProcessing
    let gate: Bool
    let color: Color

    var body: some View {
        Canvas { c, size in
            let area = PlotArea(size, low: -72, high: 18)
            let ticks = [-72,-54,-36,-18,0,18]
            area.grid(&c, labels: ticks.map { ((Double($0) + 72)/90, String($0)) },
                      levels: area.height < 90 ? [-72,-36,0,18] : ticks)
            let reference = Path { path in
                path.move(to: CGPoint(x: area.x(0), y: area.y(-72)))
                path.addLine(to: CGPoint(x: area.x(1), y: area.y(18)))
            }
            c.stroke(reference, with: .color(.mutedText), style: StrokeStyle(lineWidth: 1, dash: [4,4]))
            let threshold = gate ? settings.gateThreshold : settings.compressorThreshold
            let x = area.x((threshold+72)/90)
            c.fill(Path(CGRect(x: x, y: area.y(18), width: 1, height: area.height)), with: .color(.gold))
            area.trace(&c, color: color) { unit in
                let db = -72 + 90 * unit
                return gate ? settings.gatedDB(db) : settings.compressedDB(db)
            }
        }.accessibilityHidden(true)
    }
}
