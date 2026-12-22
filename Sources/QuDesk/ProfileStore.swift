import Foundation
import MixCore

/// Save only the portable metadata schema. Application Support stays outside Git.
struct ProfileStore {
    let directory: URL
    static var local: ProfileStore {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return ProfileStore(directory:root.appendingPathComponent("com.4rkooo.qu32mac", isDirectory:true))
    }
    var fileURL: URL { directory.appendingPathComponent("Current.qu32profile") }
    var backupURL: URL { directory.appendingPathComponent("Previous.qu32profile") }

    static func read(_ url: URL) throws -> ChurchProfile {
        guard try url.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile == true else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        let file = try FileHandle(forReadingFrom:url)
        defer { try? file.close() }
        let data = try file.read(upToCount:ChurchProfile.maxBytes + 1) ?? Data()
        return try ChurchProfile.decode(data)
    }
    func save(_ value: ChurchProfile) throws {
        let data = try value.encoded()
        let fm = FileManager.default
        try fm.createDirectory(at:directory, withIntermediateDirectories:true)
        if fm.fileExists(atPath:fileURL.path) {
            // An unreadable file must never destroy the last good backup.
            if let previous = try? Self.read(fileURL) {
                try export(previous, to:backupURL)
            } else {
                let damaged = directory.appendingPathComponent("Unreadable-\(UUID()).qu32profile")
                try fm.copyItem(at:fileURL, to:damaged)
            }
        }
        try data.write(to:fileURL, options:.atomic)
    }
    func export(_ profile: ChurchProfile, to url: URL) throws {
        try profile.encoded().write(to:url, options:.atomic)
    }
}
