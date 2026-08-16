//
//  POPOSImageLogging.swift
//  SF POPOS
//
//  Logging for the cloud image system.
//
//  Storage paths and POPOS names are app content, so they are logged publicly to make
//  problems diagnosable. Anything tied to a person — user IDs, emails, auth tokens, file
//  URLs inside the app container — is never logged here.
//

import Foundation
import os

enum POPOSImageLog {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.sfpopos.app"

    /// Firestore image metadata.
    static let metadata = Logger(subsystem: subsystem, category: "POPOSImageMetadata")
    /// Online image loading and caching.
    static let loading = Logger(subsystem: subsystem, category: "POPOSImageLoading")
    /// The offline photo pack.
    static let offline = Logger(subsystem: subsystem, category: "POPOSOfflinePhotos")
}
