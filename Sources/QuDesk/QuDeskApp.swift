import SwiftUI

@main
@MainActor
final class QuDeskApp: NSObject, NSApplicationDelegate {
    private let model = WindowModel(profileStore: .local)
    private var window: DeskWindow?

    static func main() {
        let application = NSApplication.shared
        let delegate = QuDeskApp()
        application.delegate = delegate
        application.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { application.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let desk = DeskWindow(model:model)
        window = desk
        installMenus()
        desk.setFrameAutosaveName("Qu32Surface")
        desk.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillResignActive(_ notification: Notification) { model.voice.cancel() }

    func applicationWillTerminate(_ notification: Notification) { model.close() }

    private func installMenus() {
        let main = NSMenu()
        func menu(_ name: String) -> NSMenu {
            let item = main.addItem(withTitle:name,action:nil,keyEquivalent:"")
            let submenu = NSMenu(title:name)
            item.submenu = submenu
            return submenu
        }
        let app = menu("Qu-32")
        app.addItem(withTitle:"About Qu-32",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(.separator())
        app.addItem(withTitle:"Hide Qu-32",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"Quit Qu-32",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = menu("Edit")
        edit.addItem(withTitle:"Cut",action:#selector(NSText.cut(_:)),keyEquivalent:"x")
        edit.addItem(withTitle:"Copy",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        edit.addItem(withTitle:"Paste",action:#selector(NSText.paste(_:)),keyEquivalent:"v")
        edit.addItem(withTitle:"Select All",action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")
        let view = menu("View")
        view.addItem(withTitle:"Toggle Side Window",action:#selector(DeskWindow.toggleWidth),keyEquivalent:"k").target = window
        view.addItem(withTitle:"Minimize",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        NSApp.mainMenu = main
    }
}
