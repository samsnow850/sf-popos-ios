//
//  OpenNowWidget.swift
//  SF POPOS Widgets
//
//  "Which hidden space can I sit in right now?" — the question the app exists to answer,
//  put on the home screen so it gets asked more often.
//

import POPOSShared
import SwiftUI
import WidgetKit

// MARK: - Timeline

struct OpenNowEntry: TimelineEntry {
    let date: Date
    let spaces: [POPOSWidgetSpace]
    let openCount: Int

    var featured: POPOSWidgetSpace? { spaces.first }

    static func placeholder(at date: Date = Date()) -> OpenNowEntry {
        OpenNowEntry(date: date, spaces: POPOSWidgetSpace.samples, openCount: POPOSWidgetSpace.samples.count)
    }

    static func snapshot(at date: Date) -> OpenNowEntry {
        let open = POPOSWidgetData.openNow(at: date)
        guard !open.isEmpty else { return OpenNowEntry(date: date, spaces: [], openCount: 0) }
        return OpenNowEntry(date: date, spaces: Array(POPOSWidgetData.rotated(open, at: date).prefix(8)), openCount: open.count)
    }
}

struct OpenNowProvider: TimelineProvider {
    func placeholder(in context: Context) -> OpenNowEntry {
        .placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (OpenNowEntry) -> Void) {
        completion(context.isPreview ? .placeholder() : .snapshot(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OpenNowEntry>) -> Void) {
        let entries = POPOSWidgetData.refreshDates(from: Date()).map(OpenNowEntry.snapshot(at:))
        let next = entries.last.map { $0.date.addingTimeInterval(POPOSWidgetData.rotationInterval) } ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: entries, policy: .after(next)))
    }
}

// MARK: - Views

struct OpenNowWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: OpenNowEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                small
            case .systemMedium:
                medium
            case .systemLarge:
                large
            case .accessoryRectangular:
                accessoryRectangular
            case .accessoryInline:
                accessoryInline
            case .accessoryCircular:
                accessoryCircular
            default:
                small
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var countLabel: String {
        entry.openCount == 1 ? "1 space" : "\(entry.openCount) spaces"
    }

    // MARK: Home screen

    @ViewBuilder
    private var small: some View {
        if let featured = entry.featured {
            VStack(alignment: .leading, spacing: 0) {
                POPOSWidgetHeader(symbol: "leaf.fill", title: "OPEN NOW")
                Spacer(minLength: 6)
                POPOSWidgetHeroSpace(space: featured, nameFont: .title3, nameLineLimit: 3)
            }
            .widgetURL(featured.deepLink)
        } else {
            closedState.widgetURL(POPOSWidgetLink.map)
        }
    }

    @ViewBuilder
    private var medium: some View {
        if let featured = entry.featured {
            VStack(alignment: .leading, spacing: 8) {
                POPOSWidgetHeader(symbol: "leaf.fill", title: "OPEN NOW", trailing: countLabel)

                Link(destination: featured.deepLink) {
                    POPOSWidgetHeroSpace(space: featured, nameFont: .title3, nameLineLimit: 1)
                }

                Divider()

                VStack(spacing: 6) {
                    ForEach(Array(entry.spaces.dropFirst().prefix(2))) { space in
                        Link(destination: space.deepLink) {
                            POPOSWidgetSpaceRow(space: space)
                        }
                    }
                }

                Spacer(minLength: 0)
            }
        } else {
            closedState.widgetURL(POPOSWidgetLink.map)
        }
    }

    @ViewBuilder
    private var large: some View {
        if let featured = entry.featured {
            VStack(alignment: .leading, spacing: 10) {
                POPOSWidgetHeader(symbol: "leaf.fill", title: "OPEN NOW", trailing: countLabel)

                Link(destination: featured.deepLink) {
                    POPOSWidgetHeroSpace(space: featured, nameFont: .title2, nameLineLimit: 2)
                }

                Divider()

                VStack(spacing: 10) {
                    ForEach(Array(entry.spaces.dropFirst().prefix(5))) { space in
                        Link(destination: space.deepLink) {
                            POPOSWidgetSpaceRow(space: space)
                        }
                    }
                }

                Spacer(minLength: 0)

                Link(destination: POPOSWidgetLink.map) {
                    HStack(spacing: 4) {
                        Image(systemName: "map")
                        Text("See them all on the map")
                    }
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(POPOSWidgetStyle.brand)
                }
            }
        } else {
            closedState.widgetURL(POPOSWidgetLink.map)
        }
    }

    private var closedState: some View {
        POPOSWidgetEmptyState(
            symbol: "moon.stars",
            title: "Nothing open right now",
            message: "Most POPOS open in the morning. Browse the map to plan your next visit."
        )
    }

    // MARK: Lock screen

    @ViewBuilder
    private var accessoryRectangular: some View {
        if let featured = entry.featured {
            VStack(alignment: .leading, spacing: 1) {
                Text("OPEN NOW")
                    .font(.caption2.weight(.bold))
                    .widgetAccentable()
                Text(featured.name)
                    .font(.headline)
                    .lineLimit(1)
                Text(featured.status)
                    .font(.caption2)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(featured.deepLink)
        } else {
            Text("No POPOS open right now")
                .font(.caption)
                .widgetURL(POPOSWidgetLink.map)
        }
    }

    @ViewBuilder
    private var accessoryInline: some View {
        if let featured = entry.featured {
            Label("\(featured.name) · \(featured.status)", systemImage: "leaf.fill")
                .widgetURL(featured.deepLink)
        } else {
            Label("No POPOS open now", systemImage: "leaf")
                .widgetURL(POPOSWidgetLink.map)
        }
    }

    private var accessoryCircular: some View {
        VStack(spacing: 0) {
            Image(systemName: "leaf.fill")
                .font(.caption2)
            Text("\(entry.openCount)")
                .font(.title3.weight(.semibold))
            Text("open")
                .font(.system(size: 9))
        }
        .widgetURL(POPOSWidgetLink.map)
    }
}

// MARK: - Widget

struct OpenNowWidget: Widget {
    static let kind = POPOSWidgetKind.openNow

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: OpenNowProvider()) { entry in
            OpenNowWidgetView(entry: entry)
        }
        .configurationDisplayName("Open Now")
        .description("A hidden public space you can walk into right now.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryRectangular,
            .accessoryInline,
            .accessoryCircular
        ])
    }
}

#Preview("Small", as: .systemSmall) {
    OpenNowWidget()
} timeline: {
    OpenNowEntry.placeholder()
}

#Preview("Medium", as: .systemMedium) {
    OpenNowWidget()
} timeline: {
    OpenNowEntry.placeholder()
}

#Preview("Large", as: .systemLarge) {
    OpenNowWidget()
} timeline: {
    OpenNowEntry.placeholder()
}
