import Foundation

/// Trainingsplan (Dez. 2026): A Samstag, B Montag, C Mittwoch oder Donnerstag.
enum SamplePlans {
    private static func pe(_ name: String, _ sets: Int, _ min: Int, _ max: Int, rest: Int, inc: Double? = nil,
                           cue: String? = nil, video: String? = nil, by source: String? = nil) -> PlanExercise {
        PlanExercise(exerciseId: ExerciseLibrary.slug(name), sets: sets, warmupSets: 0, repMin: min, repMax: max,
                     restSeconds: rest, increment: inc, cue: cue, videoURL: video, videoSource: source)
    }
    private static func yt(_ id: String) -> String { "https://www.youtube.com/watch?v=\(id)" }

    static var all: [WorkoutPlan] {
        [
            WorkoutPlan(name: "Training A – Samstag", exercises: [
                pe("Brustpresse (Maschine)", 3, 6, 10, rest: 150, video: yt("lzStaoQuFG8"), by: "Crimefood"),
                pe("Latziehen (breit)", 3, 8, 12, rest: 120, cue: "Obergriff.", video: yt("JUruRn5Y6Zc"), by: "Coach Stef"),
                pe("Beinpresse", 3, 8, 12, rest: 150, video: yt("envAdDzXz0k"), by: "Crimefood"),
                pe("Seitheben stehend (Maschine)", 3, 12, 20, rest: 60, inc: 2.5, video: yt("-Y5Bn1vUDSE"), by: "Crimefood"),
                pe("Butterfly (Maschine)", 2, 10, 15, rest: 60, cue: "Pec Deck.", video: yt("4x9DdhvieI4"), by: "Crimefood"),
                pe("Bizepscurls (Maschine)", 2, 8, 12, rest: 60, video: yt("M7WBtDC9bu8"), by: "SPEEDFIT"),
                pe("Trizepsdrücken am Kabel (Seil)", 2, 10, 15, rest: 60, video: yt("yk6VdVwww5k"), by: "Coach Stef"),
                pe("Kabelcrunches (kniend)", 3, 10, 15, rest: 60, video: yt("QR3vANGukK8"), by: "Leo Fanner")
            ], info: "Schwerpunkt Brust und Rückenbreite."),
            WorkoutPlan(name: "Training B – Montag", exercises: [
                pe("Klimmzüge", 3, 5, 12, rest: 150, cue: "Oder Latzug eng. Video: Kraftschule.TV (kein Link angegeben)."),
                pe("Schräge Brustpresse (Maschine)", 3, 6, 10, rest: 150, cue: "Obere Brust.", video: yt("QQ-U91Nb8FY"), by: "Crimefood"),
                pe("Hackenschmidt-Kniebeugen (Hack Squat)", 3, 8, 12, rest: 150, cue: "Oder Beinpresse.", video: yt("oDXmXUFUa7c"), by: "Crimefood"),
                pe("Rudermaschine (Brust gestützt)", 3, 8, 12, rest: 120, cue: "Rudern sitzend, Maschine mit Brustpolster. Rückendicke.", video: yt("7bcxbp8uUso"), by: "SPEEDFIT"),
                pe("Beinbeuger sitzend", 2, 10, 15, rest: 90, cue: "Beinbeuger Maschine (sitzend oder liegend).", video: yt("-it_EmIE-KY"), by: "Crimefood"),
                pe("Seitheben am Kabel (einarmig)", 2, 12, 20, rest: 60, video: yt("pwMrkJwjevw"), by: "Crimefood"),
                pe("Reverse Butterfly (Maschine)", 2, 12, 20, rest: 60, cue: "Hintere Schulter, Haltung.", video: yt("uXFjLXgIcYc"), by: "Coach Stef"),
                pe("Hammercurls am Kabel (Seil)", 2, 10, 15, rest: 60, cue: "Bizeps und Unterarm.", video: yt("rp3uEeLZavo"), by: "Mischa Janiec"),
                pe("Beinheben im Stütz (Captain's Chair)", 3, 10, 15, rest: 60, cue: "Unterer Bauch.", video: yt("5nAgDpa7x6s"), by: "Lebe Stark")
            ], info: "Schwerpunkt Rücken und Beine."),
            WorkoutPlan(name: "Training C – Mittwoch/Donnerstag", exercises: [
                pe("Schulterpresse (Maschine)", 3, 8, 12, rest: 120, video: yt("J1eb8vKUc48"), by: "Crimefood"),
                pe("Dip-Maschine sitzend", 3, 6, 12, rest: 120, cue: "Dips an der Maschine (oder mit Unterstützung). Brust und Trizeps.", video: yt("afY0_TRsvhI"), by: "SPEEDFIT"),
                pe("Latziehen (breit)", 3, 8, 12, rest: 120, cue: "Obergriff.", video: yt("JUruRn5Y6Zc"), by: "Coach Stef"),
                pe("Beinstrecker (Maschine)", 2, 10, 15, rest: 90, video: yt("0GK-GJ6vKBs"), by: "Crimefood"),
                pe("Beinbeuger sitzend", 2, 10, 15, rest: 90, cue: "Beinbeuger Maschine (sitzend oder liegend).", video: yt("-it_EmIE-KY"), by: "Crimefood"),
                pe("Seitheben stehend (Maschine)", 3, 12, 20, rest: 60, inc: 2.5, video: yt("-Y5Bn1vUDSE"), by: "Crimefood"),
                pe("Scottcurls (Maschine)", 3, 8, 12, rest: 60, video: yt("AR-oARBkYxI"), by: "Colossus Fitness"),
                pe("Überkopf-Trizepsstrecken am Kabel (Seil)", 3, 10, 15, rest: 60, cue: "Der Trizeps macht ca. 2/3 vom Oberarm aus.", video: yt("P74OG4x5HOY"), by: "Elite Body"),
                pe("Kabelcrunches (kniend)", 3, 10, 15, rest: 60, video: yt("QR3vANGukK8"), by: "Leo Fanner")
            ], info: "Schwerpunkt Schultern und Arme.")
        ]
    }
}
