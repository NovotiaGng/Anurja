import Foundation

/// Phone ↔ watch messages. The phone pushes snapshots and receives meals; the
/// watch does the reverse.
@MainActor
protocol CompanionLink: AnyObject {
    var onMeal: ((_ food: String, _ id: String) -> Void)? { get set }
    var onSnapshot: ((GlucoseSnapshot) -> Void)? { get set }
    func activate()
    func push(_ snapshot: GlucoseSnapshot)
    func sendMeal(food: String, id: String)
}

/// Temporary until Phase 5 (WatchConnectivity). Not connected: sends and
/// receives nothing.
@MainActor
final class UnconnectedCompanionLink: CompanionLink {
    var onMeal: ((_ food: String, _ id: String) -> Void)?
    var onSnapshot: ((GlucoseSnapshot) -> Void)?

    func activate() {}
    func push(_ snapshot: GlucoseSnapshot) {}
    func sendMeal(food: String, id: String) {}
}
