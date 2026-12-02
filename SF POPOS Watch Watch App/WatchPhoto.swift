//
//  WatchPhoto.swift
//  SF POPOS Watch Watch App
//
//  Small bundled thumbnails (about 3 MB for every place) so photos work offline on the Watch.
//

import POPOSShared
import SwiftUI
import UIKit

enum WatchPhotoCache {
    private static let cache = NSCache<NSString, UIImage>()

    static func image(for place: POPOSLocation) -> UIImage? {
        let key = place.name as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard !LocationOverrides.shouldSuppressImages(for: place),
              let url = Bundle.main.url(forResource: place.name, withExtension: "jpg"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}

/// A place photo, or the themed "Photo Coming Soon" placeholder when the Watch has none.
struct WatchPhoto: View {
    let place: POPOSLocation
    var showsPlaceholderText = false

    var body: some View {
        if let image = WatchPhotoCache.image(for: place) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            LocationImagePlaceholderView(iconSize: 20, showSubtitle: false, showTitle: showsPlaceholderText)
        }
    }
}
