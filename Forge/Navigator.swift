import SwiftUI

/// Welcher Tab offen ist und welches Training gerade läuft. Ein Training kann von überall gestartet werden,
/// darum liegt das an einer Stelle.
final class Navigator: ObservableObject {
    enum Tab: Int { case home, training, food, progress, profile }

    struct Session: Identifiable {
        let id = UUID()
        let model: WorkoutSessionModel
        let checkIn: Bool
    }

    /// Start-Tab per Startargument `-startTab N` (für automatische Screenshots).
    @Published var tab = Tab(rawValue: UserDefaults.standard.integer(forKey: "startTab")) ?? .home
    @Published var session: Session?
    /// Neues Training gewünscht, aber es gibt noch ein angefangenes. RootView fragt nach.
    @Published var waitingPlan: WorkoutPlan?

    func start(_ plan: WorkoutPlan, store: AppStore, checkIn: Bool = true) {
        guard !plan.exercises.isEmpty else { return }
        if store.activeWorkout != nil { waitingPlan = plan; return }
        let model = WorkoutSessionModel(plan: plan, custom: store.customExercises, last: store.lastByExercise,
                                        feelings: store.lastFeelings, plateaus: store.plateauExercises,
                                        deload: store.isDeloadActive)
        session = Session(model: model, checkIn: checkIn)
    }

    func resume(store: AppStore) {
        guard let snapshot = store.activeWorkout else { return }
        session = Session(model: WorkoutSessionModel(snapshot: snapshot), checkIn: false)
    }
}
