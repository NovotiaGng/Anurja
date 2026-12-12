import AnurjaKit
import Foundation
import WatchConnectivity

// Phone and watch talk over WatchConnectivity (spec 9.1 "reliable sync").
// The glance travels as application context (only the latest matters);
// sets logged on the watch travel as queued user info, which the system
// delivers even if the phone app is not running at that moment.

private enum LinkKey {
    static let glance = "glance"
    static let session = "session"
    static let set = "set"
    static let vitals = "vitals"
}

#if os(iOS)
@MainActor
final class PhoneWatchLink: NSObject, CompanionLink, WCSessionDelegate {
    var onLoggedSet: ((LoggedSet) -> Void)?
    var onVitals: ((SessionVitals) -> Void)?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ snapshot: GlanceSnapshot, todaySession: ProgramSession?) {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        var context: [String: Any] = [:]
        if let data = try? JSONEncoder().encode(snapshot) { context[LinkKey.glance] = data }
        if let todaySession, let data = try? JSONEncoder().encode(todaySession) { context[LinkKey.session] = data }
        try? session.updateApplicationContext(context)
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let data = userInfo[LinkKey.set] as? Data, let set = try? JSONDecoder().decode(LoggedSet.self, from: data) {
            Task { @MainActor in self.onLoggedSet?(set) }
        }
        if let data = userInfo[LinkKey.vitals] as? Data, let vitals = try? JSONDecoder().decode(SessionVitals.self, from: data) {
            Task { @MainActor in self.onVitals?(vitals) }
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Re-activate after the person switches to another paired watch.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
#endif

#if os(watchOS)
@MainActor
final class WatchPhoneLink: NSObject, WatchCompanionLink, WCSessionDelegate {
    var onGlance: ((GlanceSnapshot, ProgramSession?) -> Void)?

    func activate() {
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ set: LoggedSet) {
        guard let data = try? JSONEncoder().encode(set) else { return }
        WCSession.default.transferUserInfo([LinkKey.set: data])
    }

    func send(_ vitals: SessionVitals) {
        guard let data = try? JSONEncoder().encode(vitals) else { return }
        WCSession.default.transferUserInfo([LinkKey.vitals: data])
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let context = session.receivedApplicationContext
        Task { @MainActor in self.deliver(context) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.deliver(applicationContext) }
    }

    private func deliver(_ context: [String: Any]) {
        guard let data = context[LinkKey.glance] as? Data, let snapshot = try? JSONDecoder().decode(GlanceSnapshot.self, from: data) else { return }
        let session = (context[LinkKey.session] as? Data).flatMap { try? JSONDecoder().decode(ProgramSession.self, from: $0) }
        onGlance?(snapshot, session)
    }
}
#endif
