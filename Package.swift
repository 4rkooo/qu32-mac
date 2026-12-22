// swift-tools-version: 5.9
import PackageDescription

// Standalone test executables also work with Command Line Tools installations without XCTest.
let modules = ["DeskKit", "MixCore", "QuLink", "QuAudio", "QuVoice"]
let package = Package(
    name: "Qu32Mac",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "QuDesk", targets: ["QuDesk"])],
    targets: modules.map { Target.target(name: $0) } +
        modules.map { Target.executableTarget(name: $0 + "Tests", dependencies: [.byName(name: $0)], path: "Tests/" + $0 + "Tests") } +
        [.executableTarget(name: "QuDesk", dependencies: modules.map { .byName(name: $0) })]
)
