// HapticlabsIO/swift-haptics-engine v0.1.0, copied by scripts/vendor-hapticlabs-player.sh: change it there, not here.

import Foundation

/// Files rendered from haptic files and their media, kept across app restarts.
///
/// Name files after a hash of everything they're rendered from, so a cached file is never stale.
final class RenderCache: Sendable {
    private static let partialFileExtension = "partial"

    /// Partial files younger than this may still be rendering
    private static let partialFileExpiry: TimeInterval = 60 * 60

    private let rootDirectory: URL
    private let directory: URL

    /// - Parameters:
    ///   - rootDirectory: Where to keep files. Nothing else may be kept in it
    ///   - version: The version of how files are rendered. Files of other versions are dropped
    init(rootDirectory: URL, version: Int) {
        self.rootDirectory = rootDirectory
        directory = rootDirectory.appendingPathComponent("v\(version)")
    }

    /// Returns the file named `name`, rendering it with `render` first unless it's cached.
    ///
    /// - Parameter render: Writes the file it's passed completely or throws. Only files it completes
    ///   are cached, even if the app is killed while rendering
    func file(named name: String, renderingWith render: (URL) async throws -> Void) async throws -> URL {
        let fileManager = FileManager.default
        let file = directory.appendingPathComponent(name)
        if fileManager.fileExists(atPath: file.path) {
            return file
        }

        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let partialFile = directory.appendingPathComponent("\(name).\(UUID().uuidString).\(Self.partialFileExtension)")
        defer { try? fileManager.removeItem(at: partialFile) }
        try await render(partialFile)
        do {
            try fileManager.moveItem(at: partialFile, to: file)
        } catch {
            // Another renderer may have finished the same file first
            guard fileManager.fileExists(atPath: file.path) else {
                throw error
            }
        }
        return file
    }

    /// Deletes files of other versions and files left partial by renderers that were killed.
    func dropStaleFiles() {
        let fileManager = FileManager.default
        for file in contents(of: rootDirectory) where file.lastPathComponent != directory.lastPathComponent {
            try? fileManager.removeItem(at: file)
        }

        let expiredModificationDate = Date(timeIntervalSinceNow: -Self.partialFileExpiry)
        for file in contents(of: directory) where file.pathExtension == Self.partialFileExtension {
            let modificationDate = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            if let modificationDate, modificationDate < expiredModificationDate {
                try? fileManager.removeItem(at: file)
            }
        }
    }

    /// Deletes all cached files.
    func clear() {
        try? FileManager.default.removeItem(at: rootDirectory)
    }

    /// - Returns: The files in `directory`, or none if it doesn't exist
    private func contents(of directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
    }
}
