import SwiftUI
import DeskKit

@main
struct WindowPreview {
    @MainActor static func main() throws {
        // Only synthetic data. No connection, device discovery or microphone permission.
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.appearance = NSAppearance(named: .darkAqua)
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let model = WindowModel()
        let window = DeskWindow(model: model)
        func capture(_ name: String, _ width: CGFloat, _ height: CGFloat) throws {
            let size = NSSize(width: width, height: height)
            window.setContentSize(size)
            let view = window.contentView!
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            view.layoutSubtreeIfNeeded()
            let rect = view.bounds
            precondition(abs(rect.width-width)<1 && abs(rect.height-height)<1)
            guard let image = view.bitmapImageRepForCachingDisplay(in: rect) else { fatalError("Cannot allocate bitmap") }
            view.cacheDisplay(in: rect, to: image)
            let data = image.representation(using: .png, properties: [:])!
            precondition(data.count > 7000, "Unexpected blank image")
            try data.write(to: output.appendingPathComponent(name + ".png"))
            print("Captured",name, image.pixelsWide, image.pixelsHigh)
        }
        try capture("Room", 1110, 690)
        model.ask("Give the drummer a little more Main Keys")
        precondition(model.strip(4).db == -9.5)
        try capture("Mixer", 1110, 690)
        window.toggleWidth()
        precondition(window.contentView!.frame.width < 800)
        try capture("Side window", 510, 670)
        window.toggleWidth()
        precondition(window.contentView!.frame.width >= 800)
        model.pick(mode: .monitor)
        try capture("Read only", 510, 640)
        model.pick(mode: .rehearsal)
        precondition(model.strip(4).db == -9.5)
    }
}
