//
//  POPOSWidgetStyle.swift
//  SF POPOS Widgets
//
//  Shared look for both widgets: one green, one status colour, one row.
//

import SwiftUI
import WidgetKit

enum POPOSWidgetStyle {
    static let brand = Color("AccentColor")

    static func statusColor(for space: POPOSWidgetSpace) -> Color {
        guard space.isOpen else { return .secondary }
        return space.closesSoon ? .orange : brand
    }
}

/// Small-caps section header: "OPEN NOW", "SAVED SPACES".
struct POPOSWidgetHeader: View {
    let symbol: String
    let title: String
    var trailing: String?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.caption2.weight(.bold))
            Text(title)
                .font(.caption2.weight(.bold))
                .tracking(0.6)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(POPOSWidgetStyle.brand)
    }
}

/// The featured space, sized to carry a small widget on its own.
struct POPOSWidgetHeroSpace: View {
    let space: POPOSWidgetSpace
    var nameFont: Font = .headline
    var nameLineLimit: Int = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(space.name)
                .font(nameFont.weight(.semibold))
                .lineLimit(nameLineLimit)
                .minimumScaleFactor(0.75)
            Text(space.subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(space.status)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(POPOSWidgetStyle.statusColor(for: space))
                .lineLimit(1)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One compact line in the medium and large layouts.
struct POPOSWidgetSpaceRow: View {
    let space: POPOSWidgetSpace

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(space.name)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                Text(space.subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(space.status)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(POPOSWidgetStyle.statusColor(for: space))
                .lineLimit(1)
                .layoutPriority(1)
        }
    }
}

/// Shown when there is nothing to list — still tappable, so the widget always leads somewhere.
struct POPOSWidgetEmptyState: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(POPOSWidgetStyle.brand)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
            Text(message)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
