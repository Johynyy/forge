import Foundation

/// Trainingsplan (ab 22. Dezember 2026): Montag = Tag A, Mittwoch = Tag B, Freitag = Tag C.
/// Fällt ein Tag aus, geht es einfach mit dem nächsten Buchstaben weiter (siehe AppStore.nextPlan).
enum SamplePlans {
    /// Montag, Mittwoch, Freitag (1 = Sonntag … 7 = Samstag).
    static let trainingDays = [2, 4, 6]

    /// Feste IDs, damit Trainings immer dem richtigen Tag zugeordnet bleiben.
    private static func planId(_ n: Int) -> UUID {
        UUID(uuidString: String(format: "F0A6E000-2026-4C22-8000-%012d", n)) ?? UUID()
    }

    private static func pe(_ id: String, _ sets: Int, _ min: Int, _ max: Int, rest: Int, from restMin: Int? = nil,
                           inc: Double? = nil, perSide: Bool? = nil,
                           cue: String? = nil, video: String? = nil, by source: String? = nil) -> PlanExercise {
        PlanExercise(exerciseId: id, sets: sets, repMin: min, repMax: max, restSeconds: rest, increment: inc, cue: cue,
                     videoURL: video.map { "https://www.youtube.com/watch?v=\($0)" }, videoSource: source,
                     restMin: restMin, perSide: perSide)
    }

    static let all: [WorkoutPlan] = [
        WorkoutPlan(id: planId(1), name: "Tag A", exercises: [
            pe("latziehen-breit", 3, 8, 12, rest: 120, from: 90, video: "JUruRn5Y6Zc", by: "Coach Stef"),
            pe("beinpresse", 3, 10, 12, rest: 120, from: 90, video: "envAdDzXz0k", by: "Crimefood"),
            pe("brustpresse-maschine", 3, 8, 12, rest: 120, from: 90, video: "lzStaoQuFG8", by: "Crimefood"),
            pe("seitheben-stehend-maschine", 4, 12, 15, rest: 60, inc: 2.5, video: "-Y5Bn1vUDSE", by: "Crimefood"),
            pe("trizepsdruecken-am-kabel-seil", 3, 10, 12, rest: 60, video: "yk6VdVwww5k", by: "Coach Stef"),
            pe("kabelcurls-stange", 3, 10, 12, rest: 60),
            pe("wadenheben-an-der-beinpresse", 2, 12, 15, rest: 60)
        ]),
        WorkoutPlan(id: planId(2), name: "Tag B", exercises: [
            pe("rudermaschine-brust-gestuetzt", 3, 8, 12, rest: 120, from: 90, video: "7bcxbp8uUso", by: "SPEEDFIT"),
            pe("schraege-brustpresse-maschine", 3, 8, 12, rest: 120, from: 90, video: "QQ-U91Nb8FY", by: "Crimefood"),
            pe("beinbeuger-sitzend", 3, 10, 12, rest: 90, video: "-it_EmIE-KY", by: "Crimefood"),
            pe("seitheben-am-kabel-einarmig", 3, 12, 15, rest: 60, perSide: true, video: "pwMrkJwjevw", by: "Crimefood"),
            pe("reverse-butterfly-maschine", 3, 12, 15, rest: 60, video: "uXFjLXgIcYc", by: "Coach Stef"),
            pe("hammercurls-am-kabel-seil", 3, 10, 12, rest: 60, video: "rp3uEeLZavo", by: "Mischa Janiec"),
            pe("rueckenstrecker-hyperextension", 2, 12, 15, rest: 60)
        ]),
        WorkoutPlan(id: planId(3), name: "Tag C", exercises: [
            pe("latziehen-eng-neutral", 3, 8, 12, rest: 120, from: 90),
            pe("dip-maschine-sitzend", 3, 8, 12, rest: 90, video: "afY0_TRsvhI", by: "SPEEDFIT"),
            pe("beinstrecker-maschine", 3, 10, 12, rest: 60, video: "0GK-GJ6vKBs", by: "Crimefood"),
            pe("seitheben-stehend-maschine", 3, 12, 15, rest: 60, inc: 2.5, video: "-Y5Bn1vUDSE", by: "Crimefood"),
            pe("butterfly-maschine", 3, 10, 15, rest: 60, video: "4x9DdhvieI4", by: "Crimefood"),
            pe("beinbeuger-sitzend", 2, 10, 12, rest: 60, video: "-it_EmIE-KY", by: "Crimefood"),
            pe("crunch-maschine", 2, 12, 15, rest: 60)
        ])
    ]
}
