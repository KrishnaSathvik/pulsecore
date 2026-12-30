import Foundation
import PulseEngine

/// Two protected files on this phone. `records` is what the person wrote. `health` can be read from Apple Health again at any time.
nonisolated struct Store: Sendable {
    let folder: URL
    static let live = Store(folder: URL.applicationSupportDirectory.appending(path: "PulseCore", directoryHint: .isDirectory))

    private var recordsFile: URL { folder.appending(path: "records.json") }
    private var healthFile: URL { folder.appending(path: "health.json") }
    var labFolder: URL { folder.appending(path: "reports", directoryHint: .isDirectory) }

    private func prepare() throws {
        try FileManager.default.createDirectory(at: labFolder, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
        // What Health has is not copied into iCloud or computer backups.
        if FileManager.default.fileExists(atPath: healthFile.path) { var f = healthFile, v = URLResourceValues(); v.isExcludedFromBackup = true; try? f.setResourceValues(v) }
    }
    func loadRecords() -> Records? { (try? Data(contentsOf: recordsFile)).flatMap { try? Export.decoder().decode(Records.self, from: $0) } }
    func loadHealth() -> Dataset? { (try? Data(contentsOf: healthFile)).flatMap { try? JSONDecoder().decode(Dataset.self, from: $0) } }
    var hasUnreadableRecords: Bool { FileManager.default.fileExists(atPath: recordsFile.path) && loadRecords() == nil }
    func save(_ r: Records) throws { try prepare(); try Export.encoder().encode(r).write(to: recordsFile, options: [.atomic, .completeFileProtection]) }
    func save(_ d: Dataset) throws { try prepare(); try JSONEncoder().encode(d).write(to: healthFile, options: [.atomic, .completeFileProtection]); try prepare() }
    func saveReport(_ data: Data, ext: String) throws -> String {
        try prepare()
        let name = UUID().uuidString + "." + ext
        try data.write(to: labFolder.appending(path: name), options: [.atomic, .completeFileProtection])
        return name
    }
    func report(_ name: String) -> URL { labFolder.appending(path: name) }
    func removeReport(_ name: String) { try? FileManager.default.removeItem(at: report(name)) }
    func removeHealth() { try? FileManager.default.removeItem(at: healthFile) }
    func removeEverything() { try? FileManager.default.removeItem(at: folder) }
}
