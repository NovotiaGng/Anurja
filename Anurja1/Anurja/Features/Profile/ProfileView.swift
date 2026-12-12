import AnurjaKit
import CloudKit
import AuthenticationServices
import SwiftUI
import UniformTypeIdentifiers

/// Profile and settings. On iPhone it opens as a sheet from the avatar on
/// Today; on iPad it is a sidebar item.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dismiss) private var dismiss
    var presentedAsSheet = false

    var body: some View {
        List {
            if let profile = model.profile {
                Section {
                    NavigationLink {
                        ProfileEditView(profile: profile)
                    } label: {
                        HStack(spacing: 14) {
                            InitialAvatar(name: profile.name, size: 56)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.name.isEmpty ? String(localized: "Your name") : profile.name).font(
                                    .title3.bold())
                                Text(verbatim: profile.mode.label).font(.subheadline).foregroundStyle(Color.muted)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .accessibilityHint(Text("Edit your details, goal and schedule"))
                    Picker("Mode", selection: Binding(get: { profile.mode }, set: { model.switchMode(to: $0) })) {
                        ForEach(AppMode.allCases, id: \.self) { Text(verbatim: $0.label).tag($0) }
                    }
                    .pickerStyle(.navigationLink)
                }
            }
            Section("Data") {
                NavigationLink("Connected Devices") { ConnectedDevicesView() }
                NavigationLink("Sharing With Your Coach") { SharingView() }
                NavigationLink("Privacy and Your Data") { PrivacyView() }
            }
            Section("Home and gym") {
                NavigationLink("Home View") { HomeScenesView() }
            }
            Section("Reminders") {
                NavigationLink("Notifications and Quiet Hours") { NotificationSettingsView() }
            }
            if sizeClass != .regular {
                Section("Coach and trainer") {
                    ForEach(AppSection.coach) { section in
                        NavigationLink {
                            section.screen
                        } label: {
                            Text(section.title)
                        }
                    }
                }
            }
            Section("About") {
                NavigationLink("Privacy Policy") { PrivacyPolicyView() }
                NavigationLink("Acknowledgements") { AcknowledgementsView() }
            }
            Section {
                DisclaimerText(full: true)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(presentedAsSheet ? .inline : .large)
        .toolbar {
            if presentedAsSheet {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

struct ProfileEditView: View {
    @Environment(AppModel.self) private var model
    @State var profile: UserProfile
    private let currentYear = Calendar.current.component(.year, from: Date())

    var body: some View {
        Form {
            Section("About you") {
                TextField("Name", text: $profile.name, prompt: Text("Optional"))
                Picker("Year of Birth", selection: $profile.birthYear) {
                    Text("Not set").tag(Int?.none)
                    ForEach((currentYear - 90...currentYear - 8).reversed(), id: \.self) {
                        Text(verbatim: String($0)).tag(Int?.some($0))
                    }
                }
                Picker("Sex", selection: $profile.sex) { ForEach(Sex.allCases) { Text($0.label).tag($0) } }
                Picker(
                    "Height",
                    selection: Binding(
                        get: { profile.heightCm.map { Int($0.rounded()) } },
                        set: { profile.heightCm = $0.map(Double.init) })
                ) {
                    Text("Not set").tag(Int?.none)
                    ForEach(100...230, id: \.self) { Text("\($0) cm").tag(Int?.some($0)) }
                }
                Picker(
                    "Weight",
                    selection: Binding(
                        get: { profile.weightKg.map { Int($0.rounded()) } },
                        set: { profile.weightKg = $0.map(Double.init) })
                ) {
                    Text("Not set").tag(Int?.none)
                    ForEach(25...250, id: \.self) { Text("\($0) kg").tag(Int?.some($0)) }
                }
            }
            Section("Goal and schedule") {
                Picker("Goal", selection: $profile.goal) { ForEach(FitnessGoal.allCases) { Text($0.label).tag($0) } }
                Picker("Experience", selection: $profile.experience) {
                    ForEach(Experience.allCases) { Text($0.label).tag($0) }
                }
                Picker("Days a week", selection: $profile.daysPerWeek) {
                    ForEach(1...7, id: \.self) { Text(verbatim: "\($0)").tag($0) }
                }
                Picker("Minutes a session", selection: $profile.minutesPerSession) {
                    ForEach(Array(stride(from: 15, through: 120, by: 15)), id: \.self) { Text("\($0) min").tag($0) }
                }
                Picker("Where you train", selection: $profile.location) {
                    ForEach(TrainingLocation.allCases) { Text($0.label).tag($0) }
                }
            }
            if profile.mode == .athlete {
                Section("Sports") {
                    NavigationLink {
                        ScrollView {
                            SportPicker(primary: $profile.primarySportID, secondary: $profile.secondarySportIDs)
                                .padding()
                        }
                    } label: {
                        LabeledContent("Main sport", value: profile.primarySport?.name ?? String(localized: "None"))
                    }
                }
            }
            Section("Injuries") {
                TextField("Any injuries?", text: $profile.injuries, axis: .vertical)
            }
        }
        .navigationTitle("Your Details")
        .onDisappear { model.save(profile) }
    }
}
