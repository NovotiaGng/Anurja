import AnurjaKit
import Charts
import SwiftUI

/// Vitals against the person's own baseline (spec 4.1, 7.2) and training load.
struct TrendsView: View {
    enum Range: Int, CaseIterable, Identifiable {
        case week = 7, month = 30, quarter = 90
        var id: Int { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .week: "Week"
            case .month: "Month"
            case .quarter: "3 Months"
            }
        }
    }

    @Environment(AppModel.self) private var model
    @State private var range: Range = .week
    @State private var samples: [VitalKind: [VitalSample]] = [:]
    @State private var loaded = false
    @State private var connecting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TabHeader(caption: Text("Am I improving?"), title: "Trends")
                Picker("Period", selection: $range) {
                    ForEach(Range.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if loaded && isEmpty {
                    emptyState
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Training load").font(.headline)
                        LoadChart(bars: loadBars)
                    }
                    .anurjaCard(padding: 20)
                    ForEach(VitalKind.trendKinds) { kind in
                        if let recent = recent(kind), !recent.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(verbatim: kind.label).font(.headline)
                                VitalTrendChart(
                                    kind: kind, samples: recent, baselineSamples: samples[kind] ?? [],
                                    doctorRange: model.profile?.doctorRanges[kind])
                            }
                            .anurjaCard(padding: 20)
                        }
                    }
                    if canConnect {
                        OutlineButton(title: "Connect Apple Health", minHeight: 50) { connect() }
                    }
                    Text(
                        """
                        Trends compare you with your own recent normal. They are not a diagnosis. If a reading \
                        worries you, talk to a doctor.
                        """
                    )
                    .font(.footnote).foregroundStyle(Color.muted).multilineTextAlignment(.center).frame(
                        maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color.cream)
        .navigationTitle("Trends")
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 52))
                .foregroundStyle(Color.muted)
                .accessibilityHidden(true)
            Text("No Trends Yet").font(.title2.bold())
            Text("Finish a workout or connect Apple Health and your progress shows up here.")
                .font(.body).foregroundStyle(Color.muted).multilineTextAlignment(.center)
            NavigationLink {
                StartWorkoutView()
            } label: {
                Text("Start a Workout")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Color.terracotta, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
            if canConnect {
                Button("Connect Apple Health") { connect() }
                    .font(.headline)
                    .foregroundStyle(Color.terracottaText)
                    .frame(minHeight: 44)
                    .disabled(connecting)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 80)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
    }

    private var canConnect: Bool { model.services.devices.isAvailable(.healthKit) }

    private var isEmpty: Bool {
        model.workouts.allSatisfy { $0.sessionLoad == nil } && samples.values.allSatisfy(\.isEmpty)
    }

    private func connect() {
        Task {
            connecting = true
            if await model.services.devices.connect(.healthKit) {
                loaded = false
                await load()
                await model.refresh()
            }
            connecting = false
        }
    }

    /// Ninety days, so the baseline has history behind even a one-week view.
    private func load() async {
        guard !loaded else { return }
        let end = Date()
        let start = end.addingTimeInterval(-90 * 86_400)
        for kind in VitalKind.trendKinds {
            samples[kind] = await model.services.health.samples(kind, from: start, to: end)
        }
        loaded = true
    }

    private func recent(_ kind: VitalKind) -> [VitalSample]? {
        let start = Date().addingTimeInterval(-Double(range.rawValue) * 86_400)
        return samples[kind]?.filter { $0.date >= start }
    }

    /// Daily load for a week; weekly load for a month or three.
    private var loadBars: LoadChart.Bars {
        let calendar = Calendar.current
        if range == .week {
            let today = calendar.startOfDay(for: Date())
            let days = (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
            return LoadChart.Bars(
                unit: .day,
                values: days.map { day in
                    (
                        day,
                        model.workouts.filter { calendar.isDate($0.start, inSameDayAs: day) }.compactMap(\.sessionLoad)
                            .reduce(0, +)
                    )
                })
        }
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let weeks = range == .month ? 5 : 13
        return LoadChart.Bars(
            unit: .weekOfYear,
            values: (0..<weeks).reversed().compactMap { offset in
                guard let week = calendar.date(byAdding: .weekOfYear, value: -offset, to: thisWeek) else { return nil }
                return (
                    week,
                    model.workouts.filter { calendar.isDate($0.start, equalTo: week, toGranularity: .weekOfYear) }
                        .compactMap(\.sessionLoad).reduce(0, +)
                )
            })
    }
}

struct LoadChart: View {
    struct Bars {
        var unit: Calendar.Component
        var values: [(date: Date, load: Double)]
    }

    var bars: Bars

    var body: some View {
        if bars.values.allSatisfy({ $0.load == 0 }) {
            Text("Finish workouts with an effort rating to see your training load.").font(.subheadline).foregroundStyle(
                Color.muted)
        } else {
            Chart(bars.values, id: \.date) { item in
                BarMark(x: .value("Date", item.date, unit: bars.unit), y: .value("Load", item.load))
                    .foregroundStyle(Color.terracotta)
                    .cornerRadius(4)
            }
            .frame(height: 170)
            .accessibilityLabel(Text("Training load over the chosen period"))
        }
    }
}

struct VitalTrendChart: View {
    var kind: VitalKind
    var samples: [VitalSample]
    /// The longer history that "your normal" is worked out from.
    var baselineSamples: [VitalSample]
    var doctorRange: ClosedRange<Double>?

    var body: some View {
        let clean = samples.filter { !$0.isLowQuality }.sorted { $0.date < $1.date }
        if clean.isEmpty {
            Text("No \(kind.label.lowercased()) data yet.").font(.footnote).foregroundStyle(Color.muted)
        } else {
            let baseline = Self.baseline(baselineSamples.filter { !$0.isLowQuality })
            VStack(alignment: .leading, spacing: 6) {
                if let last = clean.last {
                    Text("\(last.value.formatted(.number.precision(.fractionLength(0...1)))) \(kind.unit)").font(
                        .title3.bold())
                }
                Chart {
                    if let doctorRange {
                        RectangleMark(
                            yStart: .value("Low", doctorRange.lowerBound), yEnd: .value("High", doctorRange.upperBound)
                        )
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
                    Text(
                        """
                        Dashed line: your normal, \(baseline.formatted(.number.precision(.fractionLength(0...1)))) \
                        \(kind.unit)
                        """
                    ).font(.caption).foregroundStyle(Color.muted)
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
    let samples = (0..<30).map {
        VitalSample(
            kind: .restingHeartRate, value: 58 + Double($0 % 5), date: Date().addingTimeInterval(Double(-$0) * 86_400),
            sourceID: "sample")
    }
    return List {
        VitalTrendChart(kind: .restingHeartRate, samples: samples, baselineSamples: samples, doctorRange: 50...70)
    }
}
#endif
