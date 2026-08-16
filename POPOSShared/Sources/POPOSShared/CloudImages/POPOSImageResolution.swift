//
//  POPOSImageResolution.swift
//  POPOSShared
//
//  Decides, in order, where an image should come from. Kept separate from the loader so the
//  priority rules can be tested without Firebase, files, or image decoding.
//

import Foundation

public enum POPOSImageSource: Equatable, Sendable {
    /// A file the user deliberately downloaded for offline use.
    case offlineFile(URL)
    /// A file in the temporary (purgeable) cache.
    case cachedFile(URL)
    /// Firebase Storage.
    case remote(storagePath: String)
    /// An image still shipping inside the app bundle. Present only until the bundled
    /// photos are removed after migration; acts as the safety net in the meantime.
    case bundledFile(URL)

    public var isLocalFile: Bool {
        switch self {
        case .offlineFile, .cachedFile, .bundledFile: return true
        case .remote: return false
        }
    }
}

public enum POPOSImageResolver {
    /// Ordered list of places to try for one image.
    ///
    /// Priority is offline pack, then temporary cache, then Firebase Storage, then a bundled
    /// copy if one still exists. The caller walks the list and stops at the first success,
    /// which is what makes a failed cloud fetch fall back to a bundled photo instead of
    /// showing an error state.
    public static func candidates(
        storagePath: String?,
        offlineFile: (String) -> URL?,
        cachedFile: (String) -> URL?,
        bundledFile: () -> URL?
    ) -> [POPOSImageSource] {
        var sources: [POPOSImageSource] = []

        if let storagePath, !storagePath.isEmpty {
            if let url = offlineFile(storagePath) {
                sources.append(.offlineFile(url))
            }
            if let url = cachedFile(storagePath) {
                sources.append(.cachedFile(url))
            }
            sources.append(.remote(storagePath: storagePath))
        }

        if let url = bundledFile() {
            sources.append(.bundledFile(url))
        }

        return sources
    }
}
