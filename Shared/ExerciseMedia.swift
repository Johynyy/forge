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
        "rudern-sitzend-maschine": "Abbildung zeigt die gleiche Bewegung am Kabelzug."
    ]

    static func hasImages(_ exerciseId: String) -> Bool { map[exerciseId] != nil }

    static func frames(_ exerciseId: String) -> [UIImage] {
        guard let base = map[exerciseId] else { return [] }
        return (0...1).compactMap { i in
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
    @State private var frames: [UIImage] = []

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
        .onAppear { if frames.isEmpty { frames = ExerciseMedia.frames(exerciseId) } }
    }
}
