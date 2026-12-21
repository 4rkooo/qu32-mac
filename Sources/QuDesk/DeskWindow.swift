import SwiftUI

/// A single surface, resized in place so the selected channel and mix stay put.
@MainActor
final class DeskWindow: NSWindow {
    private var previousWideFrame: NSRect?

    init(model: WindowModel) {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1200,height:800)
        let size = NSSize(width:min(1110,screen.width-20),height:min(700,screen.height-46))
        super.init(contentRect:NSRect(origin:.zero,size:size),
                   styleMask:[.titled,.closable,.miniaturizable,.resizable],
                   backing:.buffered, defer:false)
        title = "Qu-32  ·  Rehearsal & monitoring"
        isReleasedWhenClosed = false
        titlebarAppearsTransparent = true
        backgroundColor = NSColor(srgbRed:0.1,green:0.12,blue:0.15,alpha:1)
        appearance = NSAppearance(named:.darkAqua)
        let host = NSHostingView(rootView:Surface(model:model, resize:{ [weak self] in
            self?.toggleWidth()
        }))
        host.sizingOptions = []
        contentView = host
        contentMinSize = NSSize(width: 490, height: 600)
        setContentSize(size)
        center()
    }

    @objc func toggleWidth() {
        guard let area = (screen ?? NSScreen.main)?.visibleFrame else { return }
        if frame.width >= 800 {
            previousWideFrame = frame
            let width = min(510,area.width)
            setFrame(NSRect(x:area.maxX-width-8, y:frame.minY, width:width, height:frame.height),
                     display:true)
        } else {
            let width = min(1110,area.width)
            let fallback = NSRect(x:area.midX-width/2,y:frame.minY,width:width,height:frame.height)
            let target = previousWideFrame.flatMap { area.contains($0) ? $0 : nil } ?? fallback
            setFrame(target,display:true)
        }
    }
}
