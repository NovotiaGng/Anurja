import AnurjaKit
import SwiftUI

struct TrainView: View {
    @Environment(AppModel.self) private var model
    @State private var scanning = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TabHeader(caption: Text("Choose what to do"), title: "Train") {
                    HStack(spacing: 20) {
                        Button("Scan") { scanning = true }
                            .accessibilityLabel(Text("Scan gym equipment"))
                        NavigationLink("History") { WorkoutHistoryView() }
                    }
                }
                TodayWorkoutCard()
                CardRows {
                    if let program = model.program {
                        NavigationLink {
                            ProgramDetailView(program: program)
                        } label: {
                            NavigationRow(
                                title: Text(verbatim: program.name),
                                detail: Text("\(program.daysPerWeek) days a week · \(program.weeks) weeks"))
                        }
                        RowDivider()
                    }
                    NavigationLink {
                        DetectionHomeView()
                    } label: {
                        NavigationRow(
                            title: Text("Count reps with your camera"),
                            detail: Text("Counts your reps and checks your form"))
                    }
                    if let last = model.workouts.first {
                        RowDivider()
                        Button {
                            model.start(WorkoutPlan(repeating: last))
                        } label: {
                            NavigationRow(
                                title: Text("Repeat your last workout"), detail: Text(verbatim: last.title),
                                chevron: false)
                        }
                    }
                }
                .buttonStyle(.plain)
                SectionCaption(text: "Explore")
                CardRows {
                    NavigationLink {
                        SportLibraryView()
                    } label: {
                        NavigationRow(title: Text("Sports"))
                    }
                    RowDivider()
                    NavigationLink {
                        TrainingTypeLibraryView()
                    } label: {
                        NavigationRow(title: Text("Training Types"))
                    }
                    RowDivider()
                    NavigationLink {
                        ProgramLibraryView()
                    } label: {
                        NavigationRow(title: Text("Programs"))
                    }
                    RowDivider()
                    NavigationLink {
                        ExerciseLibraryView()
                    } label: {
                        NavigationRow(title: Text("Exercises"))
                    }
                    RowDivider()
                    NavigationLink {
                        EquipmentLibraryView()
                    } label: {
                        NavigationRow(title: Text("Equipment"))
                    }
                    RowDivider()
                    NavigationLink {
                        PersonalBestsView()
                    } label: {
                        NavigationRow(title: Text("Personal Bests"))
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color.cream)
        .navigationTitle("Train")
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $scanning) { ScanEquipmentView() }
    }
}

/// Today's planned session, or a way to start any workout.
struct TodayWorkoutCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let session = model.todaySession(), let next = model.nextSession(),
                Calendar.current.isDateInToday(next.date), next.session == session {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today: \(session.name)").font(.title2.bold()).foregroundStyle(Color.ink)
                    Text("\(model.profile?.minutesPerSession ?? 45) min · \(session.items.count) exercises").font(
                        .subheadline
                    ).foregroundStyle(Color.muted)
                }
                PrimaryButton(title: "Start Workout") { model.start(WorkoutPlan(session: session)) }
                NavigationLink {
                    StartWorkoutView()
                } label: {
                    OutlineLabel(title: "Start a Different Workout")
                }
                .buttonStyle(.plain)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nothing planned today").font(.title2.bold()).foregroundStyle(Color.ink)
                    Text("Log any workout, or take the rest.").font(.subheadline).foregroundStyle(Color.muted)
                }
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
            }
        }
        .anurjaCard(padding: 20)
    }
}

/// A row that opens another screen: title, optional detail, chevron.
struct NavigationRow: View {
    var title: Text
    var detail: Text?
    var chevron = true

    var body: some View {
        CardRow {
            VStack(alignment: .leading, spacing: 2) {
                title.font(.body.weight(detail == nil ? .regular : .semibold)).foregroundStyle(Color.ink)
                if let detail {
                    detail.font(.subheadline).foregroundStyle(Color.muted)
                }
            }
            Spacer(minLength: 8)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }
}
