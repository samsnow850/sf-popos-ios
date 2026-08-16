//
//  POPOSImageIdentity.swift
//  POPOSShared
//
//  Naming rules shared by the app and the migration script. Every Storage path and
//  every on-disk offline filename is derived from these functions, so the two sides
//  stay in sync without a lookup table.
//

import Foundation

/// The image sizes stored in Firebase Storage for a POPOS.
///
/// `thumbnail` is a small crop used in lists, search, cards, and map previews.
/// `main` is the larger hero shown on the details page. `gallery` covers the
/// remaining carousel photos, numbered from 1.
public enum POPOSImageVariant: Hashable, Sendable {
    case thumbnail
    case main
    case gallery(Int)

    /// Stable string used in Firestore metadata and the offline manifest.
    public var rawValue: String {
        switch self {
        case .thumbnail: return "thumbnail"
        case .main: return "main"
        case .gallery(let index): return "gallery/\(index)"
        }
    }

    public init?(rawValue: String) {
        switch rawValue {
        case "thumbnail":
            self = .thumbnail
        case "main":
            self = .main
        default:
            guard rawValue.hasPrefix("gallery/"),
                  let index = Int(rawValue.dropFirst("gallery/".count)),
                  index >= 1 else { return nil }
            self = .gallery(index)
        }
    }

    /// Display-size variants are the large files; the thumbnail is deliberately small.
    public var isFullSize: Bool {
        self != .thumbnail
    }
}

/// Derives Storage paths and offline filenames from a POPOS name.
public enum POPOSImageIdentity {
    /// Root folder for POPOS photos inside the Storage bucket.
    public static let storageRoot = "popos"

    /// File extension used by the migrated images.
    public static let imageFileExtension = "webp"

    /// Fallback identifier when a name contains no usable characters.
    public static let unknownPOPOID = "unknown"

    /// Converts a POPOS display name into a stable, path-safe identifier.
    ///
    /// The same algorithm is implemented in `scripts/popos_images/identity.py`; changing
    /// one without the other will orphan already-uploaded files.
    public static func popoID(forLocationName name: String) -> String {
        var characters: [Character] = []
        var previousWasSeparator = false

        for scalar in name.lowercased().unicodeScalars {
            let isAllowed = (scalar.value >= 97 && scalar.value <= 122) // a-z
                || (scalar.value >= 48 && scalar.value <= 57)          // 0-9
            if isAllowed {
                characters.append(Character(scalar))
                previousWasSeparator = false
            } else if !previousWasSeparator {
                characters.append("-")
                previousWasSeparator = true
            }
        }

        while characters.first == "-" { characters.removeFirst() }
        while characters.last == "-" { characters.removeLast() }

        let slug = String(characters)
        return slug.isEmpty ? unknownPOPOID : slug
    }

    /// Full Storage object path, e.g. `popos/100-first/gallery/2.webp`.
    public static func storagePath(popoID: String, variant: POPOSImageVariant) -> String {
        "\(storageRoot)/\(popoID)/\(variant.rawValue).\(imageFileExtension)"
    }

    /// Reverses `storagePath(popoID:variant:)`. Returns `nil` for anything outside
    /// the POPOS image tree so unexpected objects are never treated as POPOS photos.
    public static func components(fromStoragePath path: String) -> (popoID: String, variant: POPOSImageVariant)? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 3, parts[0] == storageRoot, !parts[1].isEmpty else { return nil }

        let popoID = parts[1]
        let remainder = parts.dropFirst(2).joined(separator: "/")
        guard let dotIndex = remainder.lastIndex(of: "."),
              remainder[remainder.index(after: dotIndex)...].lowercased() == imageFileExtension else {
            return nil
        }

        let variantRaw = String(remainder[remainder.startIndex..<dotIndex])
        guard let variant = POPOSImageVariant(rawValue: variantRaw) else { return nil }
        return (popoID, variant)
    }

    // MARK: - Offline filenames

    /// Longest sanitized prefix kept in an offline filename before the hash suffix.
    private static let filenamePrefixLimit = 80

    /// Flattens a Storage path into a single filesystem-safe filename.
    ///
    /// The readable prefix makes the offline folder easy to inspect while debugging; the
    /// FNV-1a suffix guarantees two different Storage paths can never collide even when
    /// their sanitized prefixes are identical or truncated.
    public static func offlineFilename(forStoragePath path: String) -> String {
        let fileExtension = path.split(separator: ".").count > 1
            ? String(path[path.index(after: path.lastIndex(of: ".")!)...]).lowercased()
            : imageFileExtension
        let sanitizedExtension = sanitize(fileExtension, allowingDot: false)

        let withoutExtension: String
        if let dotIndex = path.lastIndex(of: ".") {
            withoutExtension = String(path[path.startIndex..<dotIndex])
        } else {
            withoutExtension = path
        }

        var prefix = sanitize(withoutExtension.replacingOccurrences(of: "/", with: "_"), allowingDot: false)
        if prefix.count > filenamePrefixLimit {
            prefix = String(prefix.prefix(filenamePrefixLimit))
        }
        if prefix.isEmpty {
            prefix = "image"
        }

        let hash = String(format: "%016llx", fnv1a64(path))
        let base = "\(prefix)-\(hash)"
        return sanitizedExtension.isEmpty ? base : "\(base).\(sanitizedExtension)"
    }

    private static func sanitize(_ value: String, allowingDot: Bool) -> String {
        var result = ""
        for character in value.lowercased() {
            if character.isLetter && character.isASCII {
                result.append(character)
            } else if character.isNumber && character.isASCII {
                result.append(character)
            } else if character == "-" || character == "_" {
                result.append(character)
            } else if allowingDot && character == "." {
                result.append(character)
            } else {
                result.append("-")
            }
        }
        return result
    }

    /// Seeded FNV-1a. `Hasher` is not usable here because Swift randomizes its seed per
    /// process, which would change offline filenames on every launch.
    static func fnv1a64(_ value: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in Array(value.utf8) {
            hash ^= UInt64(byte)
            hash = hash &* 0x1000_0000_01b3
        }
        return hash
    }
}
