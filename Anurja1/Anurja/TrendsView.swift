import AnurjaKit
import Charts
import SwiftUI

/// Vitals against the person's own baseline (spec 4.1, 7.2) and training load.
struct TrendsView: View {
    @Environment(AppModel.self) private var model
    @State private var samples: [VitalKind: [VitalSample]] = [:]
    @State private var loaded = false

    var body: some View {
        List {
            Section("Training load") {
                LoadChart(weeks: weeklyLoad)
            }
            if !model.services.health.isAvailable {
                Section {
                    Label("Connect Apple Health or a watch in More, then Connected devices, to see your vitals here.", systemImage: "heart.text.square")
                        .foregroundStyle(Color.muted)
                }
            }
            ForEach(VitalKind.trendKinds) { kind in
                Section(kind.label) {
                    VitalTrendChart(kind: kind, samples: samples[kind] ?? [], doctorRange: model.profile?.doctorRanges[kind])
                }
            }
            Section {
                Text("Trends compare you with your own recent normal. They are not a diagnosis. If a reading worries you, talk to a doctor.")
                    .font(.footnote).foregroundStyle(Color.muted)
            }
        }
        .navigationTitle("Trends")
        .task {
            guard !loaded else { return }
            loaded = true
            let end = Date()
            let start = end.addingTimeInterval(-60 * 86_400)
            for kind in VitalKind.trendKinds {
                samples[kind] = await model.services.health.samples(kind, from: start, to: end)
            }
        }
    }

    /// Summed session load (effort × minutes) for each of the last eight weeks.
    private var weeklyLoad: [(week: Date, load: Double)] {
        let calendar = Calendar.current
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return (0..<8).reversed().compactMap { offset in
            guard let week = calendar.date(byAdding: .weekOfYear, value: -offset, to: thisWeek) else { return nil }
            let load = model.workouts.filter { calendar.isDate($0.start, equalTo: week, toGranularity: .weekOfYear) }.compactMap(\.sessionLoad).reduce(0, +)
            return (week, load)
        }
    }
}

struct LoadChart: View {
    var weeks: [(week: Date, load: Double)]

    var body: some View {
        if weeks.allSatisfy({ $0.load == 0 }) {
            Text("Finish workouts with an effort rating to see your weekly load.").font(.footnote).foregroundStyle(Color.muted)
        } else {
            Chart(weeks, id: \.week) { item in
                BarMark(x: .value("Week", item.week, unit: .weekOfYear), y: .value("Load", item.load))
                    .foregroundStyle(Color.terracotta)
            }
            .frame(height: 160)
            .accessibilityLabel(Text("Weekly training load for the last eight weeks"))
        }
    }
}

struct VitalTrendChart: View {
    var kind: VitalKind
    var samples: [VitalSample]
    var doctorRange: ClosedRange<Double>?

    var body: some View {
        let clean = samples.filter { !$0.isLowQuality }.sorted { $0.date < $1.date }
        if clean.isEmpty {
            Text("No \(kind.label.lowercased()) data yet.").font(.footnote).foregroundStyle(Color.muted)
        } else {
            let baseline = Self.baseline(clean)
            VStack(alignment: .leading, spacing: 6) {
                if let last = clean.last {
                    Text("\(last.value.formatted(.number.precision(.fractionLength(0...1)))) \(kind.unit)").font(.title3.bold())
                }
                Chart {
                    if let doctorRange {
                        RectangleMark(yStart: .value("Low", doctorRange.lowerBound), yEnd: .value("High", doctorRange.upperBound))
                            .foregroundStyle(Color.forest.opacity(0.12))
                    }
                    if let baseline {
                        RuleMark(y: .value("Your normal", baseline))
                            .foregroundStyle(Color.muted)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                    }
                    ForEach(clean) { sample in
                        LineMark(x: .value("Date", sample.date), y: .value(kind.label, sample.value))
                            .foregroundStyle(Color.terracotta)
                    }
                }
                .frame(height: 140)
                if let baseline {
                    Text("Dashed line: your normal, \(baseline.formatted(.number.precision(.fractionLength(0...1)))) \(kind.unit)").font(.caption).foregroundStyle(Color.muted)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// The median of everything before the last seven days.
    static func baseline(_ samples: [VitalSample]) -> Double? {
        let cutoff = Date().addingTimeInterval(-7 * 86_400)
        let values = samples.filter { $0.date < cutoff }.map(\.value).sorted()
        guard values.count >= 7 else { return nil }
        return values[values.count / 2]
    }
}

#if DEBUG
#Preview("Trends (no health data)") {
    NavigationStack { TrendsView() }.environment(AppModel.preview())
}

#Preview("Vital chart (sample)") {
    let samples = (0..<30).map { VitalSample(kind: .restingHeartRate, value: 58 + Double($0 % 5), date: Date().addingTimeInterval(Double(-$0) * 86_400), sourceID: "sample") }
    return List { VitalTrendChart(kind: .restingHeartRate, samples: samples, doctorRange: 50...70) }
}
#endif
