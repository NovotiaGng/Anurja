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
    static let motionStream = "motionStream"
    static let ping = "ping"
    static let received = "received"
    static let replied = "replied"
}

#if os(iOS)
@MainActor
final class PhoneWatchLink: NSObject, CompanionLink, WCSessionDelegate {
    var onLoggedSet: ((LoggedSet) -> Void)?
    var onVitals: ((SessionVitals) -> Void)?
    var onMotion: (([MotionSample]) -> Void)?
    private var clock = ClockOffset()
    private var pinger: Task<Void, Never>?

    var isWatchReachable: Bool { WCSession.isSupported() && WCSession.default.isReachable }

    /// Live messages need the watch app open; sets and vitals use queued
    /// transfers instead. The clock offset is measured at the start of the
    /// stream and again every 10 seconds (spec 8.6 step 3).
    func startMotionStream() {
        guard isWatchReachable else { return }
        WCSession.default.sendMessage([LinkKey.motionStream: true], replyHandler: nil)
        pinger?.cancel()
        pinger = Task { @MainActor in
            while !Task.isCancelled {
                for _ in 0..<5 { ping() }
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    func stopMotionStream() {
        pinger?.cancel()
        pinger = nil
        guard isWatchReachable else { return }
        WCSession.default.sendMessage([LinkKey.motionStream: false], replyHandler: nil)
    }

    private func ping() {
        let sent = Date().timeIntervalSince1970
        WCSession.default.sendMessage(
            [LinkKey.ping: sent],
            replyHandler: { reply in
                let received = Date().timeIntervalSince1970
                guard let watchReceived = reply[LinkKey.received] as? Double,
                    let watchReplied = reply[LinkKey.replied] as? Double
                else { return }
                Task { @MainActor in
                    self.clock.add(
                        .init(sent: sent, watchReceived: watchReceived, watchReplied: watchReplied, received: received))
                }
            })
    }

    nonisolated func session(_ session: WCSession, didReceiveMessageData messageData: Data) {
        guard let samples = try? JSONDecoder().decode([MotionSample].self, from: messageData) else { return }
        Task { @MainActor in
            // Until the first round trip there is no offset; those samples
            // cannot be matched to frames, so they are dropped.
            guard let offset = self.clock.offset else { return }
            self.onMotion?(
                samples.map { sample in
                    var moved = sample
                    moved.time -= offset
                    return moved
                })
        }
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ snapshot: GlanceSnapshot, todaySession: ProgramSession?) {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isPaired,
            session.isWatchAppInstalled
        else { return }
        var context: [String: Any] = [:]
        if let data = try? JSONEncoder().encode(snapshot) { context[LinkKey.glance] = data }
        if let todaySession, let data = try? JSONEncoder().encode(todaySession) { context[LinkKey.session] = data }
        try? session.updateApplicationContext(context)
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let data = userInfo[LinkKey.set] as? Data, let set = try? JSONDecoder().decode(LoggedSet.self, from: data) {
            Task { @MainActor in self.onLoggedSet?(set) }
        }
        if let data = userInfo[LinkKey.vitals] as? Data,
            let vitals = try? JSONDecoder().decode(SessionVitals.self, from: data) {
            Task { @MainActor in self.onVitals?(vitals) }
        }
    }

    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?
    ) {}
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
    var onMotionStreamRequest: ((Bool) -> Void)?

    func send(_ motion: [MotionSample]) {
        guard WCSession.default.isReachable, let data = try? JSONEncoder().encode(motion) else { return }
        WCSession.default.sendMessageData(data, replyHandler: nil)
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let streaming = message[LinkKey.motionStream] as? Bool {
            Task { @MainActor in self.onMotionStreamRequest?(streaming) }
        }
    }

    /// Clock pings: answer at once with when the ping arrived and when the
    /// reply left.
    nonisolated func session(
        _ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void
    ) {
        let received = Date().timeIntervalSince1970
        guard message[LinkKey.ping] != nil else { return replyHandler([:]) }
        replyHandler([LinkKey.received: received, LinkKey.replied: Date().timeIntervalSince1970])
    }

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

    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?
    ) {
        let context = session.receivedApplicationContext
        Task { @MainActor in self.deliver(context) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.deliver(applicationContext) }
    }

    private func deliver(_ context: [String: Any]) {
        guard let data = context[LinkKey.glance] as? Data,
            let snapshot = try? JSONDecoder().decode(GlanceSnapshot.self, from: data)
        else { return }
        let session = (context[LinkKey.session] as? Data).flatMap {
            try? JSONDecoder().decode(ProgramSession.self, from: $0)
        }
        onGlance?(snapshot, session)
    }
}
#endif
