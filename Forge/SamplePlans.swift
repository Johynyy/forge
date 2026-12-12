import Foundation

/// Trainingsplan (Dez. 2026): Ganzkörper an 3 Tagen, Montag / Donnerstag / Samstag.
/// Fokus auf Breite (Rücken, seitliche und hintere Schulter), Oberkörper und Arme.
enum SamplePlans {
    private static func pe(_ name: String, _ sets: Int, _ min: Int, _ max: Int, rest: Int,
                           inc: Double? = nil, superset: Bool = false, cue: String) -> PlanExercise {
        PlanExercise(exerciseId: ExerciseLibrary.slug(name), sets: sets, warmupSets: 0, repMin: min, repMax: max,
                     restSeconds: rest, increment: inc, supersetWithNext: superset ? true : nil, cue: cue)
    }

    static var all: [WorkoutPlan] {
        [
            WorkoutPlan(name: "Tag A – Montag", exercises: [
                pe("Beinpresse", 3, 8, 12, rest: 120,
                   cue: "Füsse schulterbreit, Knie zeigen Richtung Zehen. Unten bleibt der Po am Polster, oben Knie nicht ganz durchdrücken."),
                pe("Wadenheben an der Beinpresse", 2, 10, 15, rest: 60,
                   cue: "Direkt nach der Beinpresse, gleiche Maschine. Nur die Fussballen auf die Platte, unten ganz dehnen, oben 1 Sekunde halten."),
                pe("Latziehen (breit)", 3, 8, 12, rest: 120,
                   cue: "Obergriff. Brust raus, Stange zur oberen Brust ziehen. Denk an «Ellbogen in die Hosentaschen», nicht weit nach hinten lehnen."),
                pe("Brustpresse (Maschine)", 3, 8, 12, rest: 120,
                   cue: "Griffe auf Brusthöhe einstellen. Schulterblätter zusammen und nach unten, Schultern nicht nach vorne rollen."),
                pe("Low Row (Maschine)", 3, 10, 12, rest: 120, inc: 2.5,
                   cue: "Rudern sitzend: Brust ans Polster, Ellbogen nah am Körper nach hinten ziehen, hinten kurz die Schulterblätter zusammendrücken."),
                pe("Seitheben stehend (Maschine)", 3, 12, 15, rest: 75, inc: 2.5,
                   cue: "Arme seitlich bis Schulterhöhe, nicht höher. Langsam ablassen."),
                pe("Kurzhantelcurls", 2, 10, 12, rest: 60, superset: true,
                   cue: "Abwechselnd mit dem Kabel-Crunch: Satz Curls, Satz Crunch, dann Pause. Ellbogen am Körper, kein Schwung."),
                pe("Kabelcrunches (kniend)", 2, 12, 15, rest: 60,
                   cue: "Oberkörper einrollen, nicht nur aus der Hüfte ziehen. Pause erst nach dem Paar Curls + Crunch.")
            ], info: "Warum diese Reihenfolge: Die grossen Übungen kommen zuerst, solange du frisch bist. Arme und Bauch am Schluss, weil sie bei den grossen Übungen schon mithelfen.",
               durationText: "ca. 60–65 Min"),
            WorkoutPlan(name: "Tag B – Donnerstag", exercises: [
                pe("Hip Thrust (Maschine)", 3, 8, 12, rest: 120,
                   cue: "Glute Builder. Kinn leicht zur Brust, oben 1 Sekunde den Po fest anspannen. Kein Hohlkreuz."),
                pe("Beinbeuger sitzend", 3, 10, 15, rest: 90,
                   cue: "Zuerst richtig einstellen. Bleibt er unangenehm: Beinbeuger liegend. Geht beides nicht: weglassen und beim Hip Thrust 4 Sätze machen."),
                pe("Schulterpresse (Maschine)", 3, 8, 12, rest: 120,
                   cue: "Griffe starten etwa auf Kinnhöhe. Rücken bleibt an der Lehne, oben Arme nicht ganz durchdrücken."),
                pe("Klimmzüge (Maschine, unterstützt)", 3, 8, 12, rest: 120,
                   cue: "Brust Richtung Griff ziehen, Ellbogen nach unten. Unten die Arme ganz strecken, damit der Rücken gedehnt wird. Steigern heisst hier: weniger Unterstützungsgewicht."),
                pe("Schräge Brustpresse (Maschine)", 3, 8, 12, rest: 120,
                   cue: "Sonst Kurzhantel-Schrägbankdrücken. Trainiert die obere Brust, das macht den Oberkörper optisch breiter. Schulterblätter zusammen."),
                pe("Seitheben am Kabel (einarmig)", 3, 12, 15, rest: 60, superset: true,
                   cue: "Abwechselnd mit Trizeps am Kabelturm. 12–15 Wdh. pro Seite. Kabel unten, Arm seitlich bis Schulterhöhe, langsam zurück. Im 3. Durchgang nur Seitheben."),
                pe("Trizepsdrücken am Kabel (Seil)", 2, 10, 15, rest: 60,
                   cue: "Ellbogen neben dem Körper, unten das Seil leicht auseinanderziehen. Pause erst nach dem Paar.")
            ], info: "Der Trizeps macht etwa zwei Drittel des Oberarms aus. Wer dickere Arme will, braucht deshalb nicht nur Bizeps.",
               durationText: "ca. 60–65 Min"),
            WorkoutPlan(name: "Tag C – Samstag", exercises: [
                pe("Hackenschmidt-Kniebeugen (Hack Squat)", 3, 8, 12, rest: 150,
                   cue: "Wenn sie sich unsicher anfühlt: Beinpresse. Rücken und Po bleiben am Polster. So tief, wie du sauber kommst, Knie Richtung Zehen."),
                pe("Hammer-Strength-Brustpresse", 3, 8, 12, rest: 120,
                   cue: "Eine andere Brustpresse als am Montag, z. B. mit Scheiben. Gleiche Regeln wie am Montag. Andere Maschine = etwas anderer Winkel."),
                pe("Latziehen einarmig", 3, 10, 12, rest: 90,
                   cue: "10–12 Wdh. pro Seite. Ellbogen nach unten zur Hüfte ziehen. Oben den Arm ganz strecken und den Rücken dehnen."),
                pe("Rudermaschine (Brust gestützt)", 3, 8, 12, rest: 120,
                   cue: "Maschine mit Scheiben oder T-Bar mit Brustpolster. Brust bleibt am Polster, dann kann der untere Rücken nichts falsch machen."),
                pe("Seitheben (Kurzhantel)", 3, 12, 15, rest: 60,
                   cue: "Leicht vorgebeugt, Arme leicht gebeugt. Lieber leichter und sauber als schwer mit Schwung."),
                pe("Reverse Butterfly (Maschine)", 2, 12, 15, rest: 60,
                   cue: "Hintere Schulter. Arme gerade nach hinten öffnen. Macht die Schulter von hinten und von der Seite runder und ist gut für die Haltung."),
                pe("Rückenstrecker (Hyperextension)", 3, 10, 15, rest: 90,
                   cue: "Rückenstrecker-Bank, sonst Rückenstrecker-Maschine. Hüfte auf dem Polster, Rücken gerade. Aus der Hüfte runter und hoch, bis der Körper eine Linie bildet, nicht ins Hohlkreuz. Trainiert hinteren Oberschenkel, Po und unteren Rücken. Wichtig, weil du viel sitzt."),
                pe("Wadenheben stehend (Maschine)", 3, 10, 15, rest: 60,
                   cue: "Maschine oder an der Beinpresse. Unten ganz dehnen, oben 1 Sekunde halten. Nicht wippen."),
                pe("Hammercurls", 2, 10, 12, rest: 60, superset: true,
                   cue: "Abwechselnd mit Trizeps über Kopf: Satz Curls, Satz Trizeps, dann Pause. Spart Zeit."),
                pe("Überkopf-Trizepsstrecken am Kabel (Seil)", 2, 10, 12, rest: 60,
                   cue: "Pause erst nach dem Paar Hammer-Curls + Trizeps."),
                pe("Beinheben im Stütz (Captain's Chair)", 2, 10, 15, rest: 60,
                   cue: "Kapitänsstuhl oder liegend. Becken leicht einrollen, nicht nur die Beine schwingen. Wenn die Zeit knapp wird, darfst du diese Übung weglassen.")
            ], info: "Am Samstag hast du mehr Zeit, deshalb gibt es hier mehr Übungen für Breite (Rücken, seitliche und hintere Schulter) und Waden.",
               durationText: "ca. 80–85 Min")
        ]
    }
}
