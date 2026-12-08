import Foundation

/// Startpläne: Ganzkörper 3× pro Woche, Fokus auf Breite (Latissimus + seitliche Schulter),
/// Oberkörper und Arme. Beine etwas weniger. Vorwiegend Maschinen; Seitheben und Curls mit Kurzhanteln.
enum SamplePlans {
    private static func pe(_ name: String, _ sets: Int, _ min: Int, _ max: Int, rest: Int = 120, warmup: Int = 0, inc: Double? = nil, superset: Bool = false) -> PlanExercise {
        PlanExercise(exerciseId: ExerciseLibrary.slug(name), sets: sets, warmupSets: warmup, repMin: min, repMax: max, restSeconds: rest, increment: inc,
                     supersetWithNext: superset ? true : nil)
    }

    static var all: [WorkoutPlan] {
        [
            WorkoutPlan(name: "Ganzkörper A", exercises: [
                pe("Brustpresse (Maschine)", 3, 6, 10, rest: 150, warmup: 1),
                pe("Latziehen (Maschine)", 3, 8, 12, rest: 120, warmup: 1),
                pe("Beinpresse", 3, 8, 12, rest: 150, warmup: 1),
                pe("Low Row (Maschine)", 2, 10, 12, rest: 120, inc: 2.5),
                pe("Kabelcrunches (kniend)", 3, 10, 15, rest: 60),
                pe("Seitheben stehend (Maschine)", 4, 12, 15, rest: 60, inc: 2.5),
                pe("Trizepsdrücken am Kabel (Seil)", 3, 10, 15, rest: 90, superset: true),
                pe("Kurzhantelcurls", 3, 8, 12, rest: 90)
            ]),
            WorkoutPlan(name: "Ganzkörper B", exercises: [
                pe("Schräge Brustpresse (Maschine)", 3, 8, 12, rest: 150, warmup: 1),
                pe("Latziehen (eng, neutral)", 3, 8, 12, rest: 120),
                pe("Schulterpresse (Maschine)", 3, 8, 12, rest: 120, warmup: 1),
                pe("Beinbeuger sitzend", 3, 10, 15, rest: 90),
                pe("Pullover-Maschine", 2, 12, 15, rest: 90),
                pe("Seitheben stehend (Maschine)", 3, 12, 20, rest: 60, inc: 2.5),
                pe("Dip-Maschine sitzend", 3, 8, 12, rest: 90, superset: true),
                pe("Hammercurls", 3, 10, 12, rest: 90)
            ]),
            WorkoutPlan(name: "Ganzkörper C", exercises: [
                pe("Hackenschmidt-Kniebeugen (Hack Squat)", 3, 8, 12, rest: 150, warmup: 1),
                pe("Brustpresse (Maschine)", 3, 10, 12, rest: 120),
                pe("Rudermaschine (Brust gestützt)", 3, 8, 12, rest: 120),
                pe("Latziehen einarmig", 2, 10, 12, rest: 90),
                pe("Crunch-Maschine", 3, 10, 15, rest: 60, inc: 2.5),
                pe("Seitheben stehend (Maschine)", 3, 12, 20, rest: 60, inc: 2.5),
                pe("Reverse Butterfly (Maschine)", 2, 12, 15, rest: 60),
                pe("Überkopf-Trizepsstrecken am Kabel (Seil)", 3, 10, 15, rest: 90, superset: true),
                pe("Schrägbankcurls (Kurzhantel)", 3, 10, 12, rest: 90)
            ])
        ]
    }
}
