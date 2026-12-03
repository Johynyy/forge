import Foundation

/// Beispielpläne zum Ausprobieren, bis dein eigener Plan eingetragen ist.
enum SamplePlans {
    private static func pe(_ name: String, _ sets: Int, _ min: Int, _ max: Int, rest: Int = 120, warmup: Int = 0) -> PlanExercise {
        PlanExercise(exerciseId: ExerciseLibrary.slug(name), sets: sets, warmupSets: warmup, repMin: min, repMax: max, restSeconds: rest)
    }

    static var all: [WorkoutPlan] {
        [
            WorkoutPlan(name: "Push", exercises: [
                pe("Bankdrücken (Langhantel)", 3, 6, 10, rest: 180, warmup: 2),
                pe("Schrägbankdrücken (Kurzhantel)", 3, 8, 12, rest: 150),
                pe("Schulterdrücken sitzend (Kurzhantel)", 3, 8, 12, rest: 120),
                pe("Seitheben (Kurzhantel)", 3, 12, 15, rest: 75),
                pe("Trizepsdrücken am Kabel (Seil)", 3, 10, 15, rest: 75)
            ]),
            WorkoutPlan(name: "Pull", exercises: [
                pe("Klimmzüge", 3, 6, 10, rest: 150),
                pe("Langhantelrudern (vorgebeugt)", 3, 8, 12, rest: 150, warmup: 1),
                pe("Latziehen (eng, neutral)", 3, 10, 12, rest: 120),
                pe("Face Pulls", 3, 12, 15, rest: 75),
                pe("SZ-Curls", 3, 8, 12, rest: 75)
            ]),
            WorkoutPlan(name: "Beine", exercises: [
                pe("Kniebeugen (Langhantel, High Bar)", 3, 6, 10, rest: 180, warmup: 2),
                pe("Rumänisches Kreuzheben (Langhantel)", 3, 8, 12, rest: 150),
                pe("Beinpresse", 3, 10, 15, rest: 120),
                pe("Beinbeuger sitzend", 3, 10, 15, rest: 90),
                pe("Wadenheben stehend (Maschine)", 4, 10, 15, rest: 60)
            ])
        ]
    }
}
