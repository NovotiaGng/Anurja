import ActivityKit
import AnurjaKit
import SwiftUI
import WidgetKit

struct GlanceEntry: TimelineEntry {
    var date: Date
    var snapshot: GlanceSnapshot?
}

struct GlanceProvider: TimelineProvider {
    private let store: any GlanceStore = AppGroupGlanceStore()

    func placeholder(in context: Context) -> GlanceEntry {
        GlanceEntry(date: Date(), snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        completion(GlanceEntry(date: Date(), snapshot: store.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        let entry = GlanceEntry(date: Date(), snapshot: store.load())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(30 * 60))))
    }
}

/// Readiness and the next session, for the Home Screen and Lock Screen.
struct ReadinessWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AnurjaReadiness", provider: GlanceProvider()) { entry in
            GlanceWidgetView(entry: entry)
        }
        .configurationDisplayName(Text("Readiness and next session"))
        .description(Text("Today's readiness and your next planned session."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct GlanceWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: GlanceEntry

    var body: some View {
        content
            .containerBackground(for: .widget) { Color.cream }
    }

    @ViewBuilder
    private var content: some View {
        let snapshot = entry.snapshot
        switch family {
        case .accessoryCircular:
            if let score = snapshot?.readinessScore {
                Gauge(value: Double(score), in: 0...100) {
                    Text("Ready")
                } currentValueLabel: {
                    Text("\(score)")
                }
                .gaugeStyle(.accessoryCircular)
            } else {
                Image(systemName: "figure.run").font(.title2).accessibilityLabel(Text("Anurja"))
            }
        case .accessoryInline:
            if let score = snapshot?.readinessScore {
                Text("Readiness \(score)")
            } else if let next = snapshot?.nextSessionName {
                Text("Next: \(next)")
            } else {
                Text("Anurja")
            }
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text(
                    snapshot?.readinessScore.map { String(localized: "Readiness \($0)") }
                        ?? String(localized: "Readiness not set")
                )
                .font(.headline)
                Text(
                    snapshot?.nextSessionName.map { String(localized: "Next: \($0)") }
                        ?? String(localized: "No session planned")
                )
                .font(.caption)
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text("Readiness").font(.caption).foregroundStyle(Color.muted)
                if let score = snapshot?.readinessScore {
                    Text("\(score)").font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(
                        Color.terracottaText)
                } else {
                    Text("Not yet").font(.title3.bold()).foregroundStyle(Color.ink)
                }
                Spacer(minLength: 0)
                if let name = snapshot?.nextSessionName {
                    Text(name).font(.subheadline.bold()).foregroundStyle(Color.ink).lineLimit(2)
                    if let date = snapshot?.nextSessionDate {
                        Text(date, format: .dateTime.weekday(.wide)).font(.caption).foregroundStyle(Color.muted)
                    }
                } else {
                    Text("Open Anurja to plan your week.").font(.caption).foregroundStyle(Color.muted)
                }
                if family == .systemMedium, let snapshot, snapshot.waterTarget > 0 {
                    ProgressView(
                        value: Double(min(snapshot.waterMillilitres, snapshot.waterTarget)),
                        total: Double(snapshot.waterTarget)
                    ) {
                        Text("Water \(snapshot.waterMillilitres) of \(snapshot.waterTarget) ml").font(.caption)
                    }
                    .tint(Color.forest)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The workout in progress on the Lock Screen and in the Dynamic Island.
struct WorkoutLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            HStack {
                VStack(alignment: .leading) {
                    Text(context.attributes.title).font(.headline)
                    Text(context.state.detail).font(.subheadline)
                }
                Spacer()
                Text(timerInterval: context.attributes.startDate...Date.distantFuture, countsDown: false)
                    .font(.title2.monospacedDigit())
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 110)
            }
            .padding()
            .activityBackgroundTint(Color.cream)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.title, systemImage: "figure.strengthtraining.traditional").font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: context.attributes.startDate...Date.distantFuture, countsDown: false)
                        .monospacedDigit().frame(maxWidth: 80)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.detail)
                }
            } compactLeading: {
                Image(systemName: "figure.strengthtraining.traditional")
            } compactTrailing: {
                Text(timerInterval: context.attributes.startDate...Date.distantFuture, countsDown: false)
                    .monospacedDigit().frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "figure.strengthtraining.traditional")
            }
        }
    }
}

@main
struct AnurjaWidgetBundle: WidgetBundle {
    var body: some Widget {
        ReadinessWidget()
        WorkoutLiveActivityWidget()
    }
}

#if DEBUG
#Preview("Small (sample)", as: .systemSmall) {
    ReadinessWidget()
} timeline: {
    GlanceEntry(
        date: Date(),
        snapshot: GlanceSnapshot(
            readinessScore: 74, readinessBand: .green, nextSessionName: "Full body A", nextSessionDate: Date(),
            waterMillilitres: 750, waterTarget: 2500))
    GlanceEntry(date: Date(), snapshot: nil)
}

#Preview("Rectangular (sample)", as: .accessoryRectangular) {
    ReadinessWidget()
} timeline: {
    GlanceEntry(
        date: Date(),
        snapshot: GlanceSnapshot(
            readinessScore: 52, readinessBand: .amber, nextSessionName: "Upper 1", nextSessionDate: Date(),
            waterMillilitres: 0, waterTarget: 2500))
}
#endif
