//
//  SavedSpacesWidget.swift
//  SF POPOS Widgets
//
//  The spaces the user already cares about, with whether they can walk in right now.
//  Reads favorites from the shared app group; the app reloads this timeline when they change.
//

import POPOSShared
import SwiftUI
import WidgetKit

// MARK: - Timeline

struct SavedSpacesEntry: TimelineEntry {
    let date: Date
    let spaces: [POPOSWidgetSpace]

    static func placeholder(at date: Date = Date()) -> SavedSpacesEntry {
        SavedSpacesEntry(date: date, spaces: Array(POPOSWidgetSpace.samples.prefix(4)))
    }

    static func snapshot(at date: Date) -> SavedSpacesEntry {
        SavedSpacesEntry(date: date, spaces: POPOSWidgetData.favorites(at: date))
    }
}

struct SavedSpacesProvider: TimelineProvider {
    func placeholder(in context: Context) -> SavedSpacesEntry {
        .placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (SavedSpacesEntry) -> Void) {
        completion(context.isPreview ? .placeholder() : .snapshot(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SavedSpacesEntry>) -> Void) {
        let entries = POPOSWidgetData.refreshDates(from: Date()).map(SavedSpacesEntry.snapshot(at:))
        let next = entries.last.map { $0.date.addingTimeInterval(POPOSWidgetData.rotationInterval) } ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: entries, policy: .after(next)))
    }
}

// MARK: - Views

struct SavedSpacesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SavedSpacesEntry

    var body: some View {
        Group {
            if entry.spaces.isEmpty {
                emptyState.widgetURL(POPOSWidgetLink.map)
            } else {
                switch family {
                case .systemSmall:
                    small
                case .accessoryRectangular:
                    accessoryRectangular
                default:
                    list
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var openCountLabel: String {
        let open = entry.spaces.filter(\.isOpen).count
        return open == 0 ? "None open" : "\(open) open"
    }

    @ViewBuilder
    private var small: some View {
        if let first = entry.spaces.first {
            VStack(alignment: .leading, spacing: 0) {
                POPOSWidgetHeader(symbol: "bookmark.fill", title: "SAVED")
                Spacer(minLength: 6)
                POPOSWidgetHeroSpace(space: first, nameFont: .title3, nameLineLimit: 3)
                if entry.spaces.count > 1 {
                    Text("+\(entry.spaces.count - 1) more saved")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
            }
            .widgetURL(first.deepLink)
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 8) {
            POPOSWidgetHeader(symbol: "bookmark.fill", title: "SAVED SPACES", trailing: openCountLabel)

            VStack(spacing: family == .systemLarge ? 10 : 8) {
                ForEach(entry.spaces.prefix(family == .systemLarge ? 7 : 3)) { space in
                    Link(destination: space.deepLink) {
                        POPOSWidgetSpaceRow(space: space)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var accessoryRectangular: some View {
        if let first = entry.spaces.first {
            VStack(alignment: .leading, spacing: 1) {
                Text("SAVED")
                    .font(.caption2.weight(.bold))
                    .widgetAccentable()
                Text(first.name)
                    .font(.headline)
                    .lineLimit(1)
                Text(first.status)
                    .font(.caption2)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(first.deepLink)
        }
    }

    private var emptyState: some View {
        POPOSWidgetEmptyState(
            symbol: "bookmark",
            title: "No saved spaces yet",
            message: "Tap the bookmark on any POPOS and it will show up here with its hours."
        )
    }
}

// MARK: - Widget

struct SavedSpacesWidget: Widget {
    static let kind = POPOSWidgetKind.savedSpaces

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SavedSpacesProvider()) { entry in
            SavedSpacesWidgetView(entry: entry)
        }
        .configurationDisplayName("Saved Spaces")
        .description("Your bookmarked POPOS, and whether they are open right now.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}

#Preview("Small", as: .systemSmall) {
    SavedSpacesWidget()
} timeline: {
    SavedSpacesEntry.placeholder()
}

#Preview("Medium", as: .systemMedium) {
    SavedSpacesWidget()
} timeline: {
    SavedSpacesEntry.placeholder()
}
