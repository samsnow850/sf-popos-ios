//
//  POPOSImageCatalogCache.swift
//  POPOSShared
//
//  Keeps the last known image metadata on disk.
//
//  Offline photos are useless without the Storage paths that name them, so the catalog has
//  to survive a cold launch in Airplane Mode. This cache is what makes that work.
//

import Foundation

public struct POPOSImageCatalogCache: Sendable {
    private struct Payload: Codable {
        let sets: [POPOSRemoteImageSet]
        let fetchedAt: Date?
    }

    private let fileURL: URL
    /// `FileManager` isn't marked `Sendable`, but its file operations are thread-safe and this
    /// value is only read after init, so sharing it across concurrency domains is safe.
    nonisolated(unsafe) private let fileManager: FileManager

    public init(fileURL: URL, fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.fileManager = fileManager
    }

    /// Stored beside the offline manifest so "Remove Download" and a factory reset clear both.
    public init(fileStore: OfflineImageFileStore, fileManager: FileManager = .default) {
        self.init(
            fileURL: fileStore.rootDirectory.appendingPathComponent("catalog.json", isDirectory: false),
            fileManager: fileManager
        )
    }

    public func load() -> POPOSImageCatalog? {
        guard let data = try? Data(contentsOf: fileURL),
              let payload = try? Self.decoder.decode(Payload.self, from: data) else {
            return nil
        }
        return POPOSImageCatalog(sets: payload.sets, fetchedAt: payload.fetchedAt)
    }

    public func save(_ catalog: POPOSImageCatalog) throws {
        let directory = fileURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: directory.path) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let payload = Payload(
            sets: catalog.setsByPOPOID.keys.sorted().compactMap { catalog.setsByPOPOID[$0] },
            fetchedAt: catalog.fetchedAt
        )
        try Self.encoder.encode(payload).write(to: fileURL, options: .atomic)
    }

    public func delete() {
        try? fileManager.removeItem(at: fileURL)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
