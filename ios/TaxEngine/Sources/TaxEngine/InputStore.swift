import Foundation

/// Keeps the form entries in one small file on the device so they're there next time.
/// The file is left out of iCloud and computer backups: entries never leave the iPhone.
public struct InputStore: Sendable {
    private let url: URL

    public init(url: URL) { self.url = url }

    /// `Application Support/inputs.json` in the app's own container
    public static var standard: InputStore {
        InputStore(url: URL.applicationSupportDirectory.appending(path: "inputs.json"))
    }

    /// The saved entries, or nil when there are none or the file can't be read
    public func load() -> TaxInputs? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(TaxInputs.self, from: data).normalized()
    }

    /// Blank inputs remove the file, so a reset leaves nothing behind
    public func save(_ inputs: TaxInputs) throws {
        guard inputs != TaxInputs() else { return try clear() }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(inputs).write(to: url, options: .atomic)
        // An atomic write replaces the file, so the flag has to be set each time
        var file = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try file.setResourceValues(values)
    }

    public func clear() throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }
}
