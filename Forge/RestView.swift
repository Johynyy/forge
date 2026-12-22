import AudioToolbox
import SwiftUI
import UserNotifications

/// Pause über den ganzen Bildschirm: Die Zeit ist auch lesbar, wenn das Handy auf der Bank liegt.
struct RestView: View {
    @ObservedObject var model: WorkoutSessionModel
    @State private var readyPulse = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let left = max(0, (model.restEnd ?? ctx.date).timeIntervalSince(ctx.date))
            let ready = left <= 0 || (model.restReady.map { ctx.date >= $0 } ?? false)
            VStack(spacing: 0) {
                HStack {
                    Text(model.planName).font(.app(16, .semibold)).foregroundStyle(Theme.secondary)
                    Spacer()
                    LiveHeartBadge(now: ctx.date, size: 17)
                }
                .frame(height: 44)
                Spacer(minLength: 12)
                timer(left: left, ready: ready)
                Spacer(minLength: 12)
                next
                HStack(spacing: 10) {
                    Button("− 15 s") { model.addRest(-15) }.buttonStyle(SecondaryButtonStyle(height: 56))
                    Button("+ 15 s") { model.addRest(15) }.buttonStyle(SecondaryButtonStyle(height: 56))
                }
                .padding(.top, 12)
                Group {
                    if ready {
                        Button("Weiter") { model.skipRest() }.buttonStyle(PrimaryButtonStyle(height: 64))
                    } else {
                        Button("Pause überspringen") { model.skipRest() }.buttonStyle(SecondaryButtonStyle(height: 64))
                    }
                }
                .padding(.top, 10).padding(.bottom, 8)
            }
            .padding(.horizontal, Space.page)
        }
        .background(Theme.background.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.impact(weight: .medium), trigger: readyPulse)
        .task(id: model.restReady) {
            guard let ready = model.restReady, await sleep(until: ready), model.restReady == ready else { return }
            readyPulse.toggle()
        }
        .task(id: model.restEnd) {
            // Am Ende vibrieren und die Pause von selbst schliessen.
            guard let end = model.restEnd, await sleep(until: end), model.restEnd == end else { return }
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, model.restEnd == end else { return }
            model.skipRest()
        }
    }

    private func sleep(until date: Date) async -> Bool {
        let wait = date.timeIntervalSinceNow
        if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
        return !Task.isCancelled
    }

    private func timer(left: TimeInterval, ready: Bool) -> some View {
        let total = Double(max(model.restTotal, 1))
        return ZStack {
            Circle().stroke(Theme.track, lineWidth: 14)
            Circle().trim(from: 0, to: min(1, left / total))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: left)
            VStack(spacing: 0) {
                Text(left > 0 ? "Pause" : "Los geht’s").font(.app(18, .semibold)).foregroundStyle(Theme.secondary)
                Text(Fmt.duration(left.rounded(.up))).font(.display(96)).foregroundStyle(.primary)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(hint(left: left, ready: ready)).font(.app(16, .medium))
                    .foregroundStyle(ready ? Theme.accentText : Theme.secondary)
            }
            .padding(24)
        }
        .frame(maxWidth: 300, maxHeight: 300)
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .combine)
    }

    private func hint(left: TimeInterval, ready: Bool) -> String {
        if left <= 0 { return " " }
        guard let readyAt = model.restReady else { return " " }
        return ready ? "Du darfst weitermachen" : "Weiter ab \(Fmt.duration((model.restEnd ?? readyAt).timeIntervalSince(readyAt)))"
    }

    @ViewBuilder private var next: some View {
        if let ex = model.current, let set = model.currentDraftSet {
            HStack(spacing: 14) {
                ExerciseThumb(exerciseId: ex.exerciseId, size: 60)
                VStack(alignment: .leading, spacing: 2) {
                    Text(ex.name).font(.app(15)).foregroundStyle(Theme.secondary).lineLimit(1)
                    Text(Fmt.set(set.weight, set.reps)).font(.display(26))
                    if let note = ex.note { Text(note).font(.app(14)).foregroundStyle(Theme.secondary).lineLimit(1) }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.primary)
            .padding(12)
            .surface()
        }
    }
}

/// Mitteilung am Ende der Pause, falls das iPhone gesperrt ist (dann vibriert es trotzdem).
enum RestNotification {
    private static let id = "forge-rest-end"

    static func schedule(at date: Date, next: String) {
        guard !DemoData.isEnabled else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let seconds = date.timeIntervalSinceNow
        guard seconds > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Pause vorbei"
        content.body = "Weiter mit \(next)"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        center.add(UNNotificationRequest(identifier: id, content: content,
                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)))
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
