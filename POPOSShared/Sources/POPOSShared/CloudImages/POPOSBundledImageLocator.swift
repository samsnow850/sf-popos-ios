//
//  POPOSBundledImageLocator.swift
//  POPOSShared
//
//  Single home for the bundled-image path resolution that used to be copy-pasted into
//  every view that showed a photo. Kept as a fallback while the bundled photos still ship;
//  once they are removed from the app target these lookups simply return nil.
//

import Foundation

public enum POPOSBundledImageLocator {
    /// Extensions present in the bundled photo set.
    private static let fileExtensions = ["jpg", "jpeg"]

    /// Finds a bundled photo for an `imageName` such as `popos/100 First/100 First-1`.
    ///
    /// Xcode has shipped this folder both as a folder reference and as a flattened resource
    /// group over the life of the project, so all four historical layouts are still tried.
    public static func filePath(forImageName imageName: String) -> String? {
        guard !imageName.isEmpty, imageName != POPOSLocation.placeholderImageName else { return nil }

        let components = imageName.split(separator: "/")
        guard let last = components.last else { return nil }
        let filename = String(last)

        if components.count >= 2 {
            let directory = components.dropLast().joined(separator: "/")
            for fileExtension in fileExtensions {
                if let path = Bundle.main.path(forResource: filename, ofType: fileExtension, inDirectory: directory) {
                    return path
                }
            }
        }

        for candidate in ["assets/\(imageName)", filename, imageName] {
            for fileExtension in fileExtensions {
                if let path = Bundle.main.path(forResource: candidate, ofType: fileExtension) {
                    return path
                }
            }
        }

        return nil
    }

    public static func fileURL(forImageName imageName: String) -> URL? {
        filePath(forImageName: imageName).map { URL(fileURLWithPath: $0) }
    }

    public static func imageExists(imageName: String) -> Bool {
        filePath(forImageName: imageName) != nil
    }

    /// Numbered bundled photos for a POPOS, e.g. `…-1`, `…-2`, … in order.
    public static func allImageNames(forBaseImageName imageName: String, limit: Int = 20) -> [String] {
        let components = imageName.split(separator: "/")
        guard components.count >= 2, let last = components.last else { return [imageName] }

        let directory = components.dropLast().joined(separator: "/")
        let baseName = String(last).replacingOccurrences(of: "-\\d+$", with: "", options: .regularExpression)
        let basePath = "\(directory)/\(baseName)"

        var names: [String] = []
        var index = 1
        while index <= limit {
            let candidate = "\(basePath)-\(index)"
            guard imageExists(imageName: candidate) else { break }
            names.append(candidate)
            index += 1
        }

        return names.isEmpty ? [imageName] : names
    }
}
