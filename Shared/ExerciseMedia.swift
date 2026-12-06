import SwiftUI

/// Bilder zur Ausführung (Start- und Endposition) aus der gemeinfreien
/// «Free Exercise DB» (github.com/yuhonas/free-exercise-db, Unlicense).
/// Jede Zuordnung wurde einzeln geprüft. Übungen ohne passende Abbildung haben keinen Eintrag.
enum ExerciseMedia {
    private static let map: [String: String] = [
        "beinbeuger-liegend": "Lying_Leg_Curls",
        "beinbeuger-sitzend": "Seated_Leg_Curl",
        "beinpresse": "Leg_Press",
        "beinstrecker-maschine": "Leg_Extensions",
        "brustpresse-maschine": "Leverage_Chest_Press",
        "dip-maschine-sitzend": "Dip_Machine",
        "hackenschmidt-kniebeugen-hack-squat": "Hack_Squat",
        "hammercurls": "Hammer_Curls",
        "kurzhantelcurls": "Dumbbell_Bicep_Curl",
        "latziehen-breit": "Wide-Grip_Lat_Pulldown",
        "latziehen-einarmig": "One_Arm_Lat_Pulldown",
        "latziehen-eng-neutral": "V-Bar_Pulldown",
        "latziehen-maschine": "Wide-Grip_Lat_Pulldown",
        "kabelcrunches-kniend": "Cable_Crunch",
        "crunch-maschine": "Ab_Crunch_Machine",
        "haengendes-knieheben": "Hanging_Leg_Raise",
        "low-row-maschine": "Seated_Cable_Rows",
        "seitheben-stehend-maschine": "Side_Lateral_Raise",
        "reverse-butterfly-maschine": "Reverse_Machine_Flyes",
        "rudermaschine-brust-gestuetzt": "Lying_T-Bar_Row",
        "rudern-sitzend-maschine": "Seated_Cable_Rows",
        "schraegbankcurls-kurzhantel": "Incline_Dumbbell_Curl",
        "schraege-brustpresse-maschine": "Leverage_Incline_Chest_Press",
        "schulterpresse-maschine": "Leverage_Shoulder_Press",
        "seitheben-kurzhantel": "Side_Lateral_Raise",
        "trizepsdruecken-am-kabel-seil": "Triceps_Pushdown_-_Rope_Attachment",
        "trizepsdruecken-am-kabel-stange": "Triceps_Pushdown",
        "ueberkopf-trizepsstrecken-am-kabel-seil": "Cable_Rope_Overhead_Triceps_Extension"
    ]

    /// Übungen, bei denen die Abbildung eine sehr ähnliche Variante zeigt.
    static let similarNote: [String: String] = [
        "rudern-sitzend-maschine": "Abbildung zeigt die gleiche Bewegung am Kabelzug.",
        "low-row-maschine": "Abbildung zeigt die gleiche Zugbewegung am Kabelzug. An der Maschine: Brust ans Polster, Griffe tief Richtung Hüfte ziehen, Ellbogen nah am Körper.",
        "seitheben-stehend-maschine": "Abbildung zeigt die gleiche Bewegung mit Kurzhanteln. An der Maschine: Höhe so einstellen, dass die Schultern auf Höhe der Drehachse sind."
    ]

    static func hasImages(_ exerciseId: String) -> Bool { map[exerciseId] != nil }

    private static var cache: [String: [UIImage]] = [:]

    static func frames(_ exerciseId: String) -> [UIImage] {
        guard let base = map[exerciseId] else { return [] }
        if let cached = cache[base] { return cached }
        let loaded = loadFrames(base)
        cache[base] = loaded
        return loaded
    }

    private static func loadFrames(_ base: String) -> [UIImage] {
        (0...1).compactMap { i in
            let name = "ex_\(base)_\(i)"
            if let url = Bundle.main.url(forResource: name, withExtension: "jpg")
                ?? Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "ExerciseImages"),
               let img = UIImage(contentsOfFile: url.path) { return img }
            return UIImage(named: name)
        }
    }
}

/// Wechselt zwischen Start- und Endposition (wie eine einfache Animation).
struct ExerciseAnimationView: View {
    let exerciseId: String
    var cornerRadius: CGFloat = 18
    /// Bilder werden direkt beim Erstellen geladen. (Früher erst in onAppear – das feuerte
    /// bei einer leeren Ansicht nie, darum waren die Animationen unsichtbar.)
    private let frames: [UIImage]

    init(exerciseId: String, cornerRadius: CGFloat = 18) {
        self.exerciseId = exerciseId
        self.cornerRadius = cornerRadius
        self.frames = ExerciseMedia.frames(exerciseId)
    }

    var body: some View {
        Group {
            if frames.count >= 2 {
                TimelineView(.periodic(from: .now, by: 1.1)) { ctx in
                    let index = Int(ctx.date.timeIntervalSinceReferenceDate / 1.1) % 2
                    ZStack(alignment: .bottomLeading) {
                        ForEach(0..<2, id: \.self) { i in
                            Image(uiImage: frames[i]).resizable().scaledToFill()
                                .opacity(i == index ? 1 : 0)
                        }
                        Text(index == 0 ? "START" : "ENDE")
                            .font(.system(size: 10, weight: .heavy))
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .foregroundStyle(.black)
                            .background(Theme.accent, in: Capsule())
                            .padding(8)
                    }
                    .animation(.easeInOut(duration: 0.45), value: index)
                }
                .aspectRatio(1.5, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        }
    }
}

/// Kleines Vorschaubild (Startposition) für Listen.
struct ExerciseThumb: View {
    let exerciseId: String
    var size: CGFloat = 56
    private let image: UIImage?

    init(exerciseId: String, size: CGFloat = 56) {
        self.exerciseId = exerciseId
        self.size = size
        self.image = ExerciseMedia.frames(exerciseId).first
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "dumbbell.fill").font(.system(size: size * 0.32, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.primary.opacity(0.07))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
    }
}
