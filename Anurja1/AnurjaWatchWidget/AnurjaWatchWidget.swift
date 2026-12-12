import AnurjaKit
import SwiftUI
import WidgetKit

struct WatchGlanceEntry: TimelineEntry {
    var date: Date
    var snapshot: GlanceSnapshot?
}

struct WatchGlanceProvider: TimelineProvider {
    private let store: any GlanceStore = AppGroupGlanceStore()

    func placeholder(in context: Context) -> WatchGlanceEntry {
        WatchGlanceEntry(date: Date(), snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchGlanceEntry) -> Void) {
        completion(WatchGlanceEntry(date: Date(), snapshot: store.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchGlanceEntry>) -> Void) {
        completion(
            Timeline(
                entries: [WatchGlanceEntry(date: Date(), snapshot: store.load())],
                policy: .after(Date().addingTimeInterval(30 * 60))))
    }
}

/// Readiness complication.
struct WatchReadinessWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AnurjaWatchReadiness", provider: WatchGlanceProvider()) { entry in
            WatchComplicationView(entry: entry)
        }
        .configurationDisplayName(Text("Readiness"))
        .description(Text("Today's readiness and next session."))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchComplicationView: View {
    @Environment(\.widgetFamily) private var family
    var entry: WatchGlanceEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                if let score = entry.snapshot?.readinessScore {
                    Gauge(value: Double(score), in: 0...100) {
                        Text("Ready")
                    } currentValueLabel: {
                        Text("\(score)")
                    }
                    .gaugeStyle(.accessoryCircular)
                } else {
                    Image(systemName: "figure.run").accessibilityLabel(Text("Anurja"))
                }
            case .accessoryInline:
                Text(
                    entry.snapshot?.readinessScore.map { String(localized: "Readiness \($0)") }
                        ?? String(localized: "Anurja"))
            default:
                VStack(alignment: .leading) {
                    Text(
                        entry.snapshot?.readinessScore.map { String(localized: "Readiness \($0)") }
                            ?? String(localized: "Readiness not set")
                    )
                    .font(.headline)
                    Text(
                        entry.snapshot?.nextSessionName.map { String(localized: "Next: \($0)") }
                            ?? String(localized: "No session planned")
                    )
                    .font(.caption)
                }
            }
        }
        .containerBackground(for: .widget) { Color.cream }
    }
}

@main
struct AnurjaWatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        WatchReadinessWidget()
    }
}
