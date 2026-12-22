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
        "wadenheben-an-der-beinpresse": "Calf_Press_On_The_Leg_Press_Machine",
        "hip-thrust-maschine": "Barbell_Hip_Thrust",
        "klimmzuege-maschine-unterstuetzt": "Band_Assisted_Pull-Up",
        "seitheben-am-kabel-einarmig": "Cable_Seated_Lateral_Raise",
        "rueckenstrecker-hyperextension": "Hyperextensions_Back_Extensions",
        "wadenheben-stehend-maschine": "Standing_Calf_Raises",
        "beinheben-im-stuetz-captain-s-chair": "Knee_Hip_Raise_On_Parallel_Bars",
        "beinheben-liegend": "Flat_Bench_Lying_Leg_Raise",
        "hammer-strength-brustpresse": "Leverage_Chest_Press",
        "butterfly-maschine": "Butterfly",
        "bizepscurls-maschine": "Machine_Bicep_Curl",
        "scottcurls-maschine": "Machine_Preacher_Curls",
        "hammercurls-am-kabel-seil": "Cable_Hammer_Curls_-_Rope_Attachment",
        "klimmzuege": "Pullups",
        "kabelcurls-stange": "Standing_Biceps_Cable_Curl",
        "ueberkopf-trizepsstrecken-am-kabel-seil": "Cable_Rope_Overhead_Triceps_Extension"
    ]

    /// Übungen, bei denen die Abbildung eine sehr ähnliche Variante zeigt.
    static let similarNote: [String: String] = [
        "rudermaschine-brust-gestuetzt": "Abbildung zeigt eine T-Bar-Maschine mit Brustpolster. An deiner Maschine: Brust ans Polster, Ellbogen nah am Körper nach hinten ziehen.",
        "hip-thrust-maschine": "Abbildung zeigt die gleiche Bewegung mit Langhantel. An der Maschine: Rücken an das Polster, Gurt bzw. Polster über die Hüfte, oben 1 Sekunde den Po anspannen.",
        "klimmzuege-maschine-unterstuetzt": "Abbildung zeigt die gleiche Bewegung mit Gummiband. An der Maschine kniest oder stehst du auf der Plattform, die dich unterstützt.",
        "seitheben-am-kabel-einarmig": "Abbildung zeigt die Bewegung beidarmig im Sitzen. Du machst sie einarmig im Stehen, Kabel unten, Arm seitlich bis Schulterhöhe.",
        "hammer-strength-brustpresse": "Abbildung zeigt eine ähnliche Brustpresse mit Hebelarmen.",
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

    private static var thumbs: [String: UIImage] = [:]

    /// Kleines Bild für Listen, einmal verkleinert und dann behalten (schnelleres Scrollen).
    static func thumbnail(_ exerciseId: String) -> UIImage? {
        guard let base = map[exerciseId] else { return nil }
        if let hit = thumbs[base] { return hit }
        guard let full = loadFrames(base).first else { return nil }
        #if os(iOS)
        let small = full.preparingThumbnail(of: CGSize(width: 320, height: 320 * full.size.height / max(full.size.width, 1))) ?? full
        #else
        let small = full
        #endif
        thumbs[base] = small
        return small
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
    var cornerRadius: CGFloat = 20
    private let frames: [UIImage]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(exerciseId: String, cornerRadius: CGFloat = 20) {
        self.exerciseId = exerciseId
        self.cornerRadius = cornerRadius
        self.frames = ExerciseMedia.frames(exerciseId)
    }

    var body: some View {
        if frames.count >= 2 {
            TimelineView(.periodic(from: .now, by: 1.3)) { ctx in
                let index = Int(ctx.date.timeIntervalSinceReferenceDate / 1.3) % 2
                Color.clear
                    .aspectRatio(1.5, contentMode: .fit)
                    .overlay {
                        ZStack {
                            Image(uiImage: frames[0]).resizable().scaledToFill()
                            Image(uiImage: frames[1]).resizable().scaledToFill().opacity(index == 1 ? 1 : 0)
                        }
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: index)
                    }
                    .overlay(alignment: .bottomLeading) {
                        Text(index == 0 ? "Start" : "Ende")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9).padding(.vertical, 5)
                            .background(.black.opacity(0.6), in: Capsule())
                            .padding(10)
                    }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel("Bilder zur Ausführung: Start- und Endposition")
        }
    }
}

/// Kleines Vorschaubild (Startposition) für Listen.
struct ExerciseThumb: View {
    let exerciseId: String
    var size: CGFloat = 56

    var body: some View {
        Group {
            if let image = ExerciseMedia.thumbnail(exerciseId) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "dumbbell.fill").font(.system(size: size * 0.32, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.control)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        .accessibilityHidden(true)
    }
}
