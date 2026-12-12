import AnurjaKit
import SwiftUI
import UniformTypeIdentifiers

struct MoreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        List {
            if let profile = model.profile {
                Section {
                    NavigationLink { ProfileEditView(profile: profile) } label: {
                        Label(profile.name.isEmpty ? String(localized: "Your profile") : profile.name, systemImage: "person.crop.circle")
                    }
                    Picker(selection: Binding(get: { profile.mode }, set: { model.switchMode(to: $0) })) {
                        ForEach(AppMode.allCases, id: \.self) { Text($0.label).tag($0) }
                    } label: {
                        Label("Mode", systemImage: "arrow.triangle.swap")
                    }
                }
            }
            Section("Data") {
                NavigationLink { ConnectedDevicesView() } label: { Label("Connected devices", systemImage: "applewatch") }
                NavigationLink { SharingView() } label: { Label("Sharing with your coach", systemImage: "person.2") }
                NavigationLink { PrivacyView() } label: { Label("Privacy and your data", systemImage: "lock.shield") }
            }
            Section("Home and gym") {
                NavigationLink { HomeScenesView() } label: { Label("Home view", systemImage: "house") }
            }
            Section("Reminders") {
                NavigationLink { NotificationSettingsView() } label: { Label("Notifications and quiet hours", systemImage: "bell") }
            }
            if sizeClass != .regular {
                Section("Coach and trainer") {
                    ForEach(AppSection.coach) { section in
                        NavigationLink { section.screen } label: { Label(section.title, systemImage: section.symbol) }
                    }
                }
            }
            Section {
                DisclaimerText()
            }
        }
        .navigationTitle("More")
    }
}

struct ProfileEditView: View {
    @Environment(AppModel.self) private var model
    @State var profile: UserProfile

    var body: some View {
        Form {
            Section("About you") {
                TextField("Name", text: $profile.name)
                MeasurementField(title: "Height (cm)", value: $profile.heightCm, range: 100...230)
                MeasurementField(title: "Weight (kg)", value: $profile.weightKg, range: 25...250)
                Picker("Sex", selection: $profile.sex) { ForEach(Sex.allCases) { Text($0.label).tag($0) } }
            }
            Section("Goal and schedule") {
                Picker("Goal", selection: $profile.goal) { ForEach(FitnessGoal.allCases) { Text($0.label).tag($0) } }
                Picker("Experience", selection: $profile.experience) { ForEach(Experience.allCases) { Text($0.label).tag($0) } }
                Stepper(value: $profile.daysPerWeek, in: 1...7) { Text("\(profile.daysPerWeek) days a week") }
                Picker("Where you train", selection: $profile.location) { ForEach(TrainingLocation.allCases) { Text($0.label).tag($0) } }
            }
            if profile.mode == .athlete {
                Section("Sports") {
                    NavigationLink {
                        ScrollView { SportPicker(primary: $profile.primarySportID, secondary: $profile.secondarySportIDs).padding() }
                    } label: {
                        LabeledContent("Main sport", value: profile.primarySport?.name ?? String(localized: "None"))
                    }
                }
            }
            Section("Injuries") {
                TextField("Any injuries?", text: $profile.injuries, axis: .vertical)
            }
        }
        .navigationTitle("Profile")
        .onDisappear { model.save(profile) }
    }
}

/// Connected devices: routes, primary source and per-type toggles (spec 9).
struct ConnectedDevicesView: View {
    @Environment(AppModel.self) private var model
    @State private var connecting: DataRoute?
    @State private var failed: DataRoute?

    var body: some View {
        let devices = model.services.devices
        List {
            if !devices.sources.isEmpty {
                Section("Connected") {
                    ForEach(devices.sources) { source in
                        NavigationLink { DataSourceView(source: source) } label: {
                            VStack(alignment: .leading) {
                                Text(source.name + (source.isPrimary ? " · " + String(localized: "primary") : ""))
                                Text(source.lastSync.map { String(localized: "Last synced \($0.formatted(.relative(presentation: .named)))") } ?? String(localized: "Not synced yet"))
                                    .font(.caption).foregroundStyle(Color.muted)
                            }
                        }
                    }
                }
            }
            Section {
                ForEach(DataRoute.allCases) { route in
                    Button {
                        connecting = route
                        Task {
                            failed = await devices.connect(route) ? nil : route
                            connecting = nil
                        }
                    } label: {
                        HStack {
                            Label {
                                VStack(alignment: .leading) {
                                    Text(route.name).foregroundStyle(Color.ink)
                                    Text(route.summary).font(.caption).foregroundStyle(Color.muted)
                                }
                            } icon: {
                                Image(systemName: route.symbol)
                            }
                            Spacer()
                            if connecting == route { ProgressView() }
                        }
                    }
                    .disabled(!devices.isAvailable(route) || connecting != nil)
                }
            } header: {
                Text("Add a connection")
            } footer: {
                Text("Greyed-out connections are not available in this version.")
            }
            if let failed {
                Section { Text("\(failed.name) did not connect. Check permissions and try again.").foregroundStyle(Color.maroon) }
            }
        }
        .navigationTitle("Connected devices")
    }
}

struct DataSourceView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var source: DataSource
    @State private var confirmDisconnect = false

    var body: some View {
        Form {
            Section {
                Toggle("Use as primary source", isOn: $source.isPrimary)
            } footer: {
                Text("When two devices record the same thing, Anurja keeps the primary source's reading.")
            }
            Section("Data types") {
                ForEach(source.types.keys.sorted { $0.label < $1.label }) { kind in
                    let setting = Binding(get: { source.types[kind] ?? DataTypeSetting() }, set: { source.types[kind] = $0 })
                    Toggle(kind.label, isOn: setting.isEnabled)
                    Toggle("Share \(kind.label.lowercased()) with my coach", isOn: setting.isSharedWithCoach)
                        .disabled(!setting.wrappedValue.isEnabled)
                        .font(.footnote)
                }
            }
            Section {
                Button("Disconnect", role: .destructive) { confirmDisconnect = true }
            }
        }
        .navigationTitle(source.name)
        .onChange(of: source) { _, value in model.services.devices.update(value) }
        .confirmationDialog("Disconnect \(source.name)?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
            Button("Disconnect and keep imported data") { disconnect(deleting: false) }
            Button("Disconnect and delete imported data", role: .destructive) { disconnect(deleting: true) }
        }
    }

    private func disconnect(deleting: Bool) {
        Task {
            await model.services.devices.disconnect(sourceID: source.id, deleteImported: deleting)
            dismiss()
        }
    }
}

/// Who you share with, per data type, with revoke (spec 10.4, 13).
struct SharingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let sync = model.services.sync
        List {
            Section {
                switch sync.state {
                case .notSignedIn:
                    Label("Sharing needs iCloud and Sign in with Apple, which arrive in a coming update. Your data stays on this device.", systemImage: "icloud.slash")
                case .idle(let last):
                    Label(last.map { String(localized: "Synced \($0.formatted(.relative(presentation: .named)))") } ?? String(localized: "Ready to sync"), systemImage: "checkmark.icloud")
                case .syncing:
                    Label("Syncing…", systemImage: "arrow.triangle.2.circlepath.icloud")
                case .pending(let count):
                    Label("\(count) changes waiting to sync", systemImage: "icloud.and.arrow.up")
                }
            }
            if !sync.shares.isEmpty {
                Section("Shared with") {
                    ForEach(sync.shares) { share in
                        NavigationLink { ShareDetailView(share: share) } label: {
                            VStack(alignment: .leading) {
                                Text(share.name)
                                Text(share.role.label).font(.caption).foregroundStyle(Color.muted)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Sharing")
    }
}

struct ShareDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var share: CoachShare
    @State private var confirmRevoke = false

    var body: some View {
        Form {
            Section {
                Toggle("Workouts", isOn: $share.sharesWorkouts)
                Toggle("Nutrition", isOn: $share.sharesNutrition)
            }
            Section("Vitals") {
                ForEach(VitalKind.allCases) { kind in
                    Toggle(kind.label, isOn: Binding(get: { share.sharedTypes.contains(kind) }, set: { on in
                        if on { share.sharedTypes.insert(kind) } else { share.sharedTypes.remove(kind) }
                    }))
                }
            }
            Section {
                Button("Stop sharing", role: .destructive) { confirmRevoke = true }
            }
        }
        .navigationTitle(share.name)
        .onChange(of: share) { _, value in model.services.sync.update(value) }
        .confirmationDialog("Stop sharing with \(share.name)?", isPresented: $confirmRevoke, titleVisibility: .visible) {
            Button("Stop sharing") { revoke(deleting: false) }
            Button("Stop sharing and delete what they have", role: .destructive) { revoke(deleting: true) }
        }
    }

    private func revoke(deleting: Bool) {
        Task {
            await model.services.sync.revoke(shareID: share.id, deleteSharedData: deleting)
            dismiss()
        }
    }
}

/// Consents, export and deletion (spec 13, DPDP Act 2023).
struct PrivacyView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmDelete = false

    var body: some View {
        List {
            Section("What Anurja stores") {
                PrivacyPoint(symbol: "iphone", text: "Workouts, meals, water and your profile, on this device.")
                PrivacyPoint(symbol: "heart.text.square", text: "Vitals are read from Apple Health or your devices only after you allow each type.")
                PrivacyPoint(symbol: "video.slash", text: "No camera video is stored unless you turn on saving clips.")
            }
            Section("Consents") {
                NavigationLink { ClipConsentView() } label: { Text("Saving detection clips") }
                NavigationLink { SharingView() } label: { Text("Sharing with your coach") }
                if let consent = model.profile?.parentalConsent {
                    LabeledContent("Parental consent", value: "\(consent.guardianName), \(consent.date.formatted(date: .abbreviated, time: .omitted))")
                }
            }
            Section("Your data") {
                ShareLink(item: ExportFile(data: Data(model.exportCSV().utf8), type: .commaSeparatedText, name: "anurja-workouts.csv"), preview: SharePreview(Text("Anurja workouts"))) {
                    Label("Export workouts (CSV)", systemImage: "square.and.arrow.up")
                }
                ShareLink(item: ExportFile(data: model.exportJSON(), type: .json, name: "anurja-my-data.json"), preview: SharePreview(Text("All your Anurja data"))) {
                    Label("Export all my data (JSON)", systemImage: "doc.badge.arrow.up")
                }
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Delete all my data", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Privacy")
        .confirmationDialog("Delete all your data?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) { model.deleteAllData() }
        } message: {
            Text("This removes your profile, workouts, meals and water logs from this device and from your iCloud, and stops sharing with coaches. Anything already written to Apple Health stays there; delete it in the Health app. This cannot be undone.")
        }
    }
}

struct ExportFile: Transferable {
    var data: Data
    var type: UTType
    var name: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .data) { file in
            let url = URL.temporaryDirectory.appending(path: file.name)
            try file.data.write(to: url, options: [.atomic, .completeFileProtection])
            return SentTransferredFile(url)
        }
    }
}

/// Home view (HomeKit) scenes and live room conditions (spec 4.3).
struct HomeScenesView: View {
    @Environment(AppModel.self) private var model
    @State private var running: String?

    var body: some View {
        List {
            if !model.services.home.isAvailable || model.places.isEmpty {
                Section {
                    Label("Home view needs access to your Home app, which arrives in a coming update.", systemImage: "house")
                        .foregroundStyle(Color.muted)
                }
            }
            ForEach(model.places) { place in
                Section(place.name) {
                    ForEach(place.scenes) { scene in
                        Button {
                            running = scene.id
                            Task {
                                await model.run(scene, in: place)
                                running = nil
                            }
                        } label: {
                            HStack {
                                Label(scene.name, systemImage: "play.circle")
                                Spacer()
                                if running == scene.id { ProgressView() }
                            }
                        }
                    }
                    ForEach(place.rooms) { room in
                        if let conditions = room.conditions {
                            ConditionsCard(room: room.name, conditions: conditions).listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                        }
                    }
                }
            }
            if let error = model.lastHomeError {
                Section { Text(error).foregroundStyle(Color.maroon) }
            }
            Section {
                ForEach(SuggestedScene.allCases, id: \.self) { scene in
                    VStack(alignment: .leading) {
                        Text(scene.name).font(.headline)
                        Text(scene.summary).font(.caption).foregroundStyle(Color.muted)
                    }
                }
            } header: {
                Text("Scenes Anurja suggests")
            } footer: {
                Text("Create these in the Home app and Anurja can run them for you.")
            }
        }
        .navigationTitle("Home view")
    }
}

struct NotificationSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var allowed: Bool?

    var body: some View {
        Form {
            Section {
                Button("Allow notifications") {
                    Task { allowed = await model.services.notifications.requestAuthorization() }
                }
                if allowed == false {
                    Text("Notifications are not available or were turned off. You can change this in Settings.").font(.footnote).foregroundStyle(Color.muted)
                }
            }
            if let profile = model.profile {
                Section {
                    Picker("Quiet from", selection: Binding(get: { profile.quietHours.startHour }, set: { update(start: $0) })) {
                        ForEach(0..<24, id: \.self) { Text(hourText($0)).tag($0) }
                    }
                    Picker("Until", selection: Binding(get: { profile.quietHours.endHour }, set: { update(end: $0) })) {
                        ForEach(0..<24, id: \.self) { Text(hourText($0)).tag($0) }
                    }
                } header: {
                    Text("Quiet hours")
                } footer: {
                    Text("No reminders arrive during quiet hours.")
                }
            }
        }
        .navigationTitle("Notifications")
    }

    private func hourText(_ hour: Int) -> String {
        Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date())?.formatted(date: .omitted, time: .shortened) ?? "\(hour)"
    }

    private func update(start: Int? = nil, end: Int? = nil) {
        guard var profile = model.profile else { return }
        if let start { profile.quietHours.startHour = start }
        if let end { profile.quietHours.endHour = end }
        model.save(profile)
    }
}

#if DEBUG
#Preview("More (sample data)") {
    NavigationStack { MoreView() }.environment(AppModel.preview())
}

#Preview("Connected devices") {
    NavigationStack { ConnectedDevicesView() }.environment(AppModel.preview())
}

#Preview("Privacy") {
    NavigationStack { PrivacyView() }.environment(AppModel.preview())
}

#Preview("Home view") {
    NavigationStack { HomeScenesView() }.environment(AppModel.preview())
}

#Preview("Notifications") {
    NavigationStack { NotificationSettingsView() }.environment(AppModel.preview())
}
#endif
