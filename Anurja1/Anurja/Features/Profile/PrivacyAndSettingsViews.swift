import AnurjaKit
import CloudKit
import AuthenticationServices
import SwiftUI
import UniformTypeIdentifiers

/// Consents, export and deletion (spec 13, DPDP Act 2023).
struct PrivacyView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmDelete = false

    var body: some View {
        List {
            Section("What Anurja stores") {
                PrivacyPoint(symbol: "iphone", text: "Workouts, meals, water and your profile, on this device.")
                PrivacyPoint(
                    symbol: "heart.text.square",
                    text: "Vitals are read from Apple Health or your devices only after you allow each type.")
                PrivacyPoint(
                    symbol: "video.slash", text: "Camera video is never stored. Rep counting runs on your device.")
            }
            Section("Consents") {
                NavigationLink {
                    ClipConsentView()
                } label: {
                    Text("Camera and video")
                }
                NavigationLink {
                    SharingView()
                } label: {
                    Text("Sharing with your coach")
                }
                if let consent = model.profile?.parentalConsent {
                    LabeledContent(
                        "Parental consent",
                        value: "\(consent.guardianName), \(consent.date.formatted(date: .abbreviated, time: .omitted))")
                }
            }
            Section("Your data") {
                ShareLink(
                    item: ExportFile(
                        data: Data(model.exportCSV().utf8), type: .commaSeparatedText, name: "anurja-workouts.csv"),
                    preview: SharePreview(Text("Anurja workouts"))
                ) {
                    Label("Export workouts (CSV)", systemImage: "square.and.arrow.up")
                }
                ShareLink(
                    item: ExportFile(data: model.exportJSON(), type: .json, name: "anurja-my-data.json"),
                    preview: SharePreview(Text("All your Anurja data"))
                ) {
                    Label("Export all my data (JSON)", systemImage: "doc.badge.arrow.up")
                }
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("Delete all my data", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Privacy")
        .confirmationDialog("Delete all your data?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) { model.deleteAllData() }
        } message: {
            Text(
                """
                This removes your profile, workouts, meals and water logs from this device and from your iCloud, \
                and stops sharing with coaches. Anything already written to Apple Health stays there; delete it in \
                the Health app. This cannot be undone.
                """
            )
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
    @AppStorage(AppSettings.sleepRoomKey) private var sleepRoomID = ""

    var body: some View {
        List {
            if !model.services.home.isAvailable {
                Section {
                    Button {
                        Task { await model.connectHome() }
                    } label: {
                        Label("Connect the Home app", systemImage: "house")
                    }
                } footer: {
                    Text(
                        """
                        Anurja reads room temperature, humidity and air quality, and runs scenes you made in the \
                        Home app. If you said no before, allow Home in Settings.
                        """
                    )
                }
            } else if model.places.isEmpty {
                Section { Label("No homes in the Home app yet.", systemImage: "house").foregroundStyle(Color.muted) }
            } else {
                Section {
                    Picker("Bedroom", selection: $sleepRoomID) {
                        Text("None").tag("")
                        ForEach(model.places.flatMap(\.rooms)) { Text($0.name).tag($0.id) }
                    }
                } footer: {
                    Text("Its overnight temperature counts towards your readiness.")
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
                            ConditionsCard(room: room.name, conditions: conditions).listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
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
                    Text("Notifications are not available or were turned off. You can change this in Settings.").font(
                        .footnote
                    ).foregroundStyle(Color.muted)
                }
            }
            if let profile = model.profile {
                Section {
                    Picker(
                        "Quiet from",
                        selection: Binding(get: { profile.quietHours.startHour }, set: { update(start: $0) })
                    ) {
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
        Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date())?.formatted(
            date: .omitted, time: .shortened) ?? "\(hour)"
    }

    private func update(start: Int? = nil, end: Int? = nil) {
        guard var profile = model.profile else { return }
        if let start { profile.quietHours.startHour = start }
        if let end { profile.quietHours.endHour = end }
        model.save(profile)
    }
}

#if DEBUG
#Preview("Profile (sample data)") {
    NavigationStack { ProfileView() }.environment(AppModel.preview())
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

/// Credits and licences for third-party code and models in the app.
struct AcknowledgementsView: View {
    private var notices: String {
        Bundle.main.url(forResource: "ThirdPartyNotices", withExtension: "txt").flatMap {
            try? String(contentsOf: $0, encoding: .utf8)
        } ?? ""
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(
                    """
                    Camera rep counting uses MediaPipe and its Pose Landmarker model, by Google, under the Apache \
                    License 2.0.
                    """
                )
                Text(verbatim: notices).font(.caption.monospaced()).textSelection(.enabled)
            }
            .padding()
        }
        .navigationTitle("Acknowledgements")
    }
}
