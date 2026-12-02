//
//  POPOSCardSnippets.swift
//  SF POPOS
//
//  SwiftUI snippets returned to Siri / Shortcuts for place results.
//

import AppIntents
import SwiftUI

@available(iOS 18.0, *)
struct POPOSPlaceCardSnippet: View {
    let place: POPOSEntity

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(place.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Spacer(minLength: 8)
                openBadge
            }

            if let placeType = place.placeType, !placeType.isEmpty {
                Text(placeType)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Text(place.address)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Text(place.openStatus)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(place.isOpenNow ? Color.green : Color.secondary)

            if let amenities = place.amenities, !amenities.isEmpty {
                Text(amenities)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var openBadge: some View {
        Text(place.isOpenNow ? "Open" : "Closed")
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                (place.isOpenNow ? Color.green : Color.secondary).opacity(0.18),
                in: Capsule()
            )
            .foregroundStyle(place.isOpenNow ? Color.green : Color.secondary)
    }
}

@available(iOS 18.0, *)
struct POPOSPlaceListCardSnippet: View {
    let places: [POPOSEntity]
    let heading: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(heading)
                .font(.headline)

            if places.isEmpty {
                Text("No matching POPOS right now.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(places.prefix(5), id: \.id) { place in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(place.name)
                                .font(.subheadline.weight(.semibold))
                            Spacer(minLength: 8)
                            Text(place.isOpenNow ? "Open" : "Closed")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(place.isOpenNow ? Color.green : Color.secondary)
                        }
                        Text(place.address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(place.openStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if place.id != places.prefix(5).last?.id {
                        Divider()
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
