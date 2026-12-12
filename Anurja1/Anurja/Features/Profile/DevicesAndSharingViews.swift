import AnurjaKit
import CloudKit
import AuthenticationServices
import SwiftUI
import UniformTypeIdentifiers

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
                        NavigationLink {
                            DataSourceView(source: source)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(source.name + (source.isPrimary ? " · " + String(localized: "primary") : ""))
                                Text(
                                    source.lastSync.map {
                                        String(
                                            localized: "Last synced \($0.formatted(.relative(presentation: .named)))")
                                    } ?? String(localized: "Not synced yet")
                                )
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
                Section {
                    Text("\(failed.name) did not connect. Check permissions and try again.").foregroundStyle(
                        Color.maroon)
                }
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
                    let setting = Binding(
                        get: { source.types[kind] ?? DataTypeSetting() }, set: { source.types[kind] = $0 })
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
            if source.route.keepsCopies {
                Button("Disconnect and keep imported data") { disconnect(deleting: false) }
                Button("Disconnect and delete imported data", role: .destructive) { disconnect(deleting: true) }
            } else {
                Button("Disconnect", role: .destructive) { disconnect(deleting: false) }
            }
        } message: {
            if !source.route.keepsCopies {
                Text("Readings already saved in your workouts stay. Anurja keeps no other copy.")
            }
        }
    }

    private func disconnect(deleting: Bool) {
        Task {
            await model.services.devices.disconnect(sourceID: source.id, deleteImported: deleting)
            dismiss()
        }
    }
}

/// iCloud sync and who you share with, per data type, with revoke
/// (spec 10.4, 11.7, 13).
struct SharingView: View {
    @Environment(AppModel.self) private var model
    @State private var inviting = false

    var body: some View {
        let sync = model.services.sync
        List {
            Section {
                if let name = sync.accountName {
                    LabeledContent("Account", value: name)
                    Toggle(
                        "Sync with iCloud",
                        isOn: Binding(
                            get: { sync.isSyncEnabled },
                            set: { enabled in
                                Task { await sync.setSyncEnabled(enabled) }
                            }))
                    status(sync.state)
                } else {
                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.fullName]
                    } onCompletion: { result in
                        guard case .success(let authorization) = result,
                            let credential = authorization.credential as? ASAuthorizationAppleIDCredential
                        else { return }
                        let name = credential.fullName.map {
                            PersonNameComponentsFormatter.localizedString(from: $0, style: .default)
                        }.flatMap { $0.isEmpty ? nil : $0 }
                        sync.signedIn(userID: credential.user, name: name)
                    }
                    .frame(height: 44)
                }
            } header: {
                Text("iCloud")
            } footer: {
                Text(
                    """
                    Your data goes to your own private iCloud, only after you turn syncing on. Anurja's team cannot \
                    read it.
                    """
                )
            }
            if sync.accountName != nil {
                Section {
                    ForEach(sync.shares) { share in
                        NavigationLink {
                            ShareDetailView(share: share)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(share.name)
                                Text(share.role.label).font(.caption).foregroundStyle(Color.muted)
                            }
                        }
                    }
                    if needsGuardian {
                        Text("A parent or guardian needs to give consent before you share with a coach.").font(
                            .footnote
                        ).foregroundStyle(Color.muted)
                    } else {
                        Button {
                            inviting = true
                        } label: {
                            Label("Invite a coach or trainer", systemImage: "person.badge.plus")
                        }
                    }
                } header: {
                    Text("Shared with")
                } footer: {
                    Text("A coach sees nothing until you choose what to share with them. You can stop at any time.")
                }
            }
        }
        .navigationTitle("Sharing")
        .sheet(isPresented: $inviting) { InviteCoachView() }
    }

    private var needsGuardian: Bool {
        guard let profile = model.profile else { return true }
        return profile.isMinor && profile.parentalConsent == nil
    }

    @ViewBuilder
    private func status(_ state: SyncState) -> some View {
        switch state {
        case .notSignedIn:
            Label(
                """
                Not syncing. Your data stays on this device. If syncing does not turn on, check that you are signed \
                in to iCloud in Settings.
                """,
                systemImage: "icloud.slash")
        case .idle(let last):
            Label(
                last.map { String(localized: "Synced \($0.formatted(.relative(presentation: .named)))") }
                    ?? String(localized: "Ready to sync"), systemImage: "checkmark.icloud")
        case .syncing:
            Label("Syncing…", systemImage: "arrow.triangle.2.circlepath.icloud")
        case .pending(let count):
            Label("\(count) changes waiting to sync", systemImage: "icloud.and.arrow.up")
        }
    }
}

/// Name the coach, then send the iCloud invitation through Messages, Mail or
/// any other sharing option.
struct InviteCoachView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var role = CoachRole.coach

    var body: some View {
        NavigationStack {
            Form {
                TextField("Coach's name", text: $name).textContentType(.name)
                Picker("Role", selection: $role) {
                    ForEach(CoachRole.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                if let container = model.services.sync.shareContainer {
                    let sync = model.services.sync
                    let (coachName, coachRole) = (name, role)
                    ShareLink(
                        item: CoachInvite(container: container) {
                            try await sync.prepareShare(name: coachName, role: coachRole)
                        },
                        preview: SharePreview(Text("Anurja training data"))
                    ) {
                        Label("Send invitation", systemImage: "square.and.arrow.up")
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .navigationTitle("Invite a coach")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

/// An iCloud share made only when the person picks how to send it.
struct CoachInvite: Transferable {
    let container: CKContainer
    let prepare: @Sendable () async throws -> CKShare

    static var transferRepresentation: some TransferRepresentation {
        CKShareTransferRepresentation { invite in
            .prepareShare(container: invite.container) { try await invite.prepare() }
        }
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
                    Toggle(
                        kind.label,
                        isOn: Binding(
                            get: { share.sharedTypes.contains(kind) },
                            set: { shared in
                                if shared { share.sharedTypes.insert(kind) } else { share.sharedTypes.remove(kind) }
                            }))
                }
            }
            Section {
                Button("Stop sharing", role: .destructive) { confirmRevoke = true }
            }
        }
        .navigationTitle(share.name)
        .onChange(of: share) { _, value in model.services.sync.update(value) }
        .confirmationDialog(
            "Stop sharing with \(share.name)?", isPresented: $confirmRevoke, titleVisibility: .visible
        ) {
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
