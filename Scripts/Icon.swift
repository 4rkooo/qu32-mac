import AppKit

// To regenerate in the repository root with Command Line Tools installed, run
// mkdir -p .build/QuDesk.iconset
// swift Scripts/Icon.swift .build/QuDesk.iconset
// iconutil -c icns .build/QuDesk.iconset -o Resources/QuDesk.icns
// Draw each density from a 1024-point master so the icon has no external assets.
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
for size in [16, 32, 128, 256, 512] {
    for density in [1, 2] {
        let pixels = size * density
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: image)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let factor = CGFloat(pixels) / 1024
        context.cgContext.scaleBy(x: factor, y: factor)
        func tile(_ rect: NSRect, _ radius: CGFloat, _ color: NSColor) {
            color.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
        }
        tile(NSRect(x: 100, y: 100, width: 824, height: 824), 192,
             NSColor(srgbRed: 0.085, green: 0.12, blue: 0.16, alpha: 1))
        let blue = NSColor(srgbRed: 0.40, green: 0.80, blue: 1.0, alpha: 1)
        let white = NSColor(srgbRed: 0.85, green: 0.91, blue: 0.97, alpha: 1)
        for (i, y) in [458.0, 659, 362].enumerated() {
            let x = CGFloat(302 + 210 * i)
            let color = i == 1 ? blue : white
            tile(NSRect(x:x-19, y:247, width:38, height:530), 19, color.withAlphaComponent(0.38))
            tile(NSRect(x:x-19, y:247, width:38, height:y-247), 19, color)
            tile(NSRect(x:x-75, y:y-77, width:150, height:154), 29, color)
            tile(NSRect(x:x-75, y:y-12, width:150, height:24), 0, NSColor(white:0.1, alpha:1))
        }
        NSGraphicsContext.restoreGraphicsState()
        let scale = density == 2 ? "@2x" : ""
        let file = output.appendingPathComponent("icon_\(size)x\(size)\(scale).png")
        try image.representation(using: .png, properties: [:])!.write(to:file)
    }
}
