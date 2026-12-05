import SwiftUI
import Charts

struct ProfileView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var health: HealthManager
    @State private var adding = false
    @State private var showAllEntries = false
    @State private var keyInput = ""
    @AppStorage(AccentChoice.storageKey) private var accentChoice = AccentChoice.limette.rawValue
    @State private var geminiStatus = ""

    private var entries: [BodyEntry] { store.body.sorted { $0.date > $1.date } }
    private var weightPoints: [BodyEntry] { store.body.filter { $0.weight != nil }.sorted { $0.date < $1.date } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HeadlineText(text: "Profil", size: 36)
                        .padding(.top, 8)

                    // Körper
                    Card {
                        SectionTitle(text: "Körpergewicht")
                        if let last = weightPoints.last?.weight {
                            HStack(alignment: .firstTextBaseline) {
                                BigNumber(value: Fmt.weight(last), unit: "kg", size: 40)
                                Spacer()
                                if let first = weightPoints.first?.weight, weightPoints.count >= 2 {
                                    let diff = ((last - first) * 10).rounded() / 10
                                    Text("\(diff >= 0 ? "+" : "")\(Fmt.weight(diff)) kg seit Start")
                                        .font(.app(13, .bold))
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .foregroundStyle(diff >= 0 ? Theme.onAccent : .white)
                                        .background(diff >= 0 ? Theme.accent : Theme.danger.opacity(0.85), in: Capsule())
                                }
                            }
                        } else {
                            Text("Trag dein Gewicht ein. Als Hardgainer ist das deine wichtigste Zahl: Steigt sie nicht, isst du zu wenig.")
                                .font(.app(14)).foregroundStyle(.secondary)
                        }
                        if weightPoints.count >= 2 {
                            let ws = weightPoints.compactMap(\.weight)
                            let lo = ((ws.min() ?? 0) - 1).rounded(.down)
                            let hi = ((ws.max() ?? 1) + 1).rounded(.up)
                            Chart(weightPoints) { e in
                                AreaMark(x: .value("Datum", e.date), yStart: .value("kg", lo), yEnd: .value("kg", e.weight ?? lo))
                                    .interpolationMethod(.monotone)
                                    .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.35), Theme.accent.opacity(0)], startPoint: .top, endPoint: .bottom))
                                LineMark(x: .value("Datum", e.date), y: .value("kg", e.weight ?? 0))
                                    .interpolationMethod(.monotone)
                                    .foregroundStyle(Theme.accent)
                                    .lineStyle(StrokeStyle(lineWidth: 3))
                            }
                            .chartYScale(domain: lo...hi)
                            .frame(height: 160)
                        }
                        Button { adding = true } label: { Label("Gewicht & Masse eintragen", systemImage: "plus") }
                            .buttonStyle(AccentButtonStyle())
                    }

                    if !entries.isEmpty {
                        Card {
                            SectionTitle(text: "Einträge", trailing: "lange drücken zum Löschen")
                            ForEach(entries.prefix(showAllEntries ? 100 : 5)) { e in
                                HStack {
                                    Text(Fmt.dayFormatter.string(from: e.date)).font(.app(15))
                                    Spacer()
                                    Text([e.weight.map { "\(Fmt.weight($0)) kg" },
                                          e.arm.map { "Arm \(Fmt.weight($0))" },
                                          e.waist.map { "Bauch \(Fmt.weight($0))" }].compactMap { $0 }.joined(separator: " · "))
                                        .font(.app(15, .bold))
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                                .contextMenu {
                                    Button(role: .destructive) { store.body.removeAll { $0.id == e.id } } label: { Label("Löschen", systemImage: "trash") }
                                }
                            }
                            if entries.count > 5 {
                                Button(showAllEntries ? "Weniger anzeigen" : "Alle \(entries.count) anzeigen") { showAllEntries.toggle() }
                                    .font(.app(14, .bold))
                            }
                        }
                    }

                    // Einstellungen
                    Card {
                        SectionTitle(text: "Einstellungen")
                        HStack {
                            Text("Standard-Pause").font(.app(16))
                            Spacer()
                            Text(Fmt.duration(TimeInterval(store.settings.defaultRest))).font(.app(16, .bold)).monospacedDigit()
                            Stepper("", value: $store.settings.defaultRest, in: 30...600, step: 15).labelsHidden()
                        }
                        Divider()
                        HStack {
                            Text("Grösse (cm)").font(.app(16))
                            Spacer()
                            TextField("z. B. 180", value: $store.settings.heightCm, format: .number)
                                .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 100)
                                .font(.app(16, .bold))
                        }
                        Divider()
                        HStack {
                            Text("Geburtsjahr").font(.app(16))
                            Spacer()
                            TextField("z. B. 2005", value: $store.settings.birthYear, format: .number.grouping(.never))
                                .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 100)
                                .font(.app(16, .bold))
                        }
                        Divider()
                        Button {
                            health.requestAccess()
                            if let url = URL(string: "x-apple-health://") { UIApplication.shared.open(url) }
                        } label: {
                            HStack {
                                Image(systemName: "heart.fill").foregroundStyle(Theme.heart)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Apple Health").font(.app(16))
                                    Text(health.totalToday > 0 ? "Verbunden ✓ · heute \(Fmt.number(health.totalToday)) kcal gelesen"
                                                               : "Noch keine Daten · antippen zum Prüfen")
                                        .font(.app(12)).foregroundStyle(health.totalToday > 0 ? Theme.accent : .secondary)
                                }
                                Spacer()
                                Image(systemName: "arrow.up.right").foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        Text("Erlaubnisse ändern: In der Health-App oben rechts auf dein Profilbild → Apps → FORGE.")
                            .font(.app(12)).foregroundStyle(.secondary)
                        Text("Grösse und Geburtsjahr nutzt die Ernährung, falls Apple Health noch nicht genug Daten hat.")
                            .font(.app(12)).foregroundStyle(.secondary)
                    }

                    // Design
                    Card {
                        SectionTitle(text: "Design · Farbe")
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 12) {
                            ForEach(AccentChoice.allCases) { c in
                                Button { accentChoice = c.rawValue } label: {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            Circle().fill(c.color).frame(width: 40, height: 40)
                                            if accentChoice == c.rawValue {
                                                Image(systemName: "checkmark").font(.system(size: 15, weight: .black)).foregroundStyle(c.onColor)
                                            }
                                        }
                                        .overlay(Circle().stroke(Color.primary.opacity(accentChoice == c.rawValue ? 0.9 : 0), lineWidth: 2).padding(-4))
                                        Text(c.name).font(.app(11, .bold)).lineLimit(1).minimumScaleFactor(0.8)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Körper-Check
                    NavigationLink { BodyScanListView() } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "figure.arms.open")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 46, height: 46)
                                .background(Theme.fat, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Körper-Check").font(.app(17, .bold))
                                Text(store.bodyScans.isEmpty ? "Alle 2 Monate: Fotos, Vergleich, KI-Analyse"
                                     : "\(store.bodyScans.count) Check\(store.bodyScans.count == 1 ? "" : "s") · Vorher/Nachher")
                                    .font(.app(13)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .padding(16)
                        .cardStyle()
                    }
                    .buttonStyle(.plain)

                    // Ernährung & KI
                    Card {
                        SectionTitle(text: "Ernährung & KI")
                        Picker("KI", selection: $store.settings.aiProvider) {
                            Text("Gemini (gratis)").tag("gemini")
                            Text("Claude (eigener Schlüssel)").tag("claude")
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: store.settings.aiProvider) { _, _ in keyInput = ""; refreshStatus() }

                        if store.settings.aiProvider == "claude" {
                            Picker("Modell", selection: $store.settings.claudeModel) {
                                ForEach(ClaudeClient.models, id: \.id) { Text($0.name).tag($0.id) }
                            }
                            .font(.app(14))
                        }

                        HStack {
                            Image(systemName: "sparkles").foregroundStyle(Theme.accent)
                            Text("\(AIService.name(store.settings))-Schlüssel").font(.app(16))
                            Spacer()
                            Text(geminiStatus).font(.app(13, .bold))
                                .foregroundStyle(AIService.hasKey(store.settings) ? Theme.accent : .secondary)
                        }
                        SecureField(AIService.hasKey(store.settings) ? "Neuen Schlüssel einfügen (ersetzt den alten)" : "API-Schlüssel einfügen", text: $keyInput)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .padding(12).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                        HStack {
                            Button("Speichern & testen") { saveAndTestKey() }
                                .buttonStyle(AccentButtonStyle(compact: true))
                                .disabled(keyInput.trimmingCharacters(in: .whitespaces).count < 20 && !AIService.hasKey(store.settings))
                            Spacer()
                            Link("Schlüssel holen", destination: URL(string: store.settings.aiProvider == "claude"
                                                                    ? "https://console.anthropic.com/settings/keys"
                                                                    : "https://aistudio.google.com/apikey")!)
                                .font(.app(14, .bold))
                        }
                        Text(store.settings.aiProvider == "claude"
                             ? "Claude-API über console.anthropic.com: separat bezahlt (nicht im Claude-Abo enthalten), Guthaben vorher aufladen. Eingaben über die API werden laut Anthropic nicht zum Training verwendet."
                             : "Gratis bei Google AI Studio. Im Gratis-Tarif darf Google Eingaben zur Verbesserung nutzen. Darum nur Essensfotos, keine persönlichen Fotos.")
                            .font(.app(12)).foregroundStyle(.secondary)
                        Text("Der Schlüssel bleibt im sicheren Speicher (Schlüsselbund) dieses iPhones.")
                            .font(.app(12)).foregroundStyle(.secondary)
                        Divider()
                        Picker("Formel (falls Apple Health fehlt)", selection: $store.settings.sex) {
                            Text("Mann").tag("m")
                            Text("Frau").tag("w")
                        }
                        .font(.app(15))
                        Stepper("Wasserziel: \(String(format: "%.1f", Double(store.settings.waterGoal) / 1000)) L",
                                value: $store.settings.waterGoal, in: 1000...5000, step: 250)
                            .font(.app(15))
                    }

                    // Erinnerungen
                    Card {
                        SectionTitle(text: "Erinnerungen")
                        Toggle("Wochenbericht am Sonntag (18:00)", isOn: $store.settings.weeklyReport).font(.app(15)).tint(Theme.accent)
                        Toggle("Abends ans Essen erinnern (20:00)", isOn: $store.settings.mealReminder).font(.app(15)).tint(Theme.accent)
                        Toggle("Trainingstage", isOn: $store.settings.trainingReminder).font(.app(15)).tint(Theme.accent)
                        if store.settings.trainingReminder {
                            HStack(spacing: 6) {
                                ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { d in
                                    let on = store.settings.trainingDays.contains(d)
                                    Button {
                                        if on { store.settings.trainingDays.removeAll { $0 == d } } else { store.settings.trainingDays.append(d) }
                                    } label: {
                                        Text(["", "So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"][d])
                                            .font(.app(13, .bold))
                                            .foregroundStyle(on ? Theme.onAccent : .primary)
                                            .frame(maxWidth: .infinity).frame(height: 36)
                                            .background(on ? Theme.accent : Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            Stepper("Uhrzeit: \(store.settings.trainingHour):00", value: $store.settings.trainingHour, in: 5...22)
                                .font(.app(15))
                        }
                    }

                    // App
                    Card {
                        SectionTitle(text: "App")
                        if let exp = AppExpiry.expirationDate {
                            let days = AppExpiry.daysLeft ?? 0
                            HStack(alignment: .firstTextBaseline) {
                                BigNumber(value: "\(max(days, 0))", unit: days == 1 ? "Tag gültig" : "Tage gültig", size: 30)
                                Spacer()
                                Text(exp.formatted(date: .abbreviated, time: .shortened)).font(.app(13)).foregroundStyle(.secondary)
                            }
                            ProgressView(value: Double(max(0, min(7, days))), total: 7).tint(days <= 1 ? Theme.danger : Theme.accent)
                            Text("Erneuern: Mac öffnen → iPhone verbinden → in Xcode ▶︎ drücken. Deine Daten bleiben erhalten.")
                                .font(.app(13)).foregroundStyle(.secondary)
                        } else {
                            Text("Ablaufdatum nicht lesbar (z. B. im Simulator).").font(.app(13)).foregroundStyle(.secondary)
                        }
                        if let team = AppExpiry.teamID {
                            HStack {
                                Text("Team-ID").font(.app(14))
                                Spacer()
                                Text(team).font(.system(size: 14, weight: .bold, design: .monospaced))
                                Button { UIPasteboard.general.string = team } label: { Image(systemName: "doc.on.doc") }
                                    .buttonStyle(.plain)
                            }
                            Text("Für Updates ohne Konflikte: Diese ID an Claude schicken (sie ist nicht geheim).")
                                .font(.app(11)).foregroundStyle(.secondary)
                        }
                        Divider()
                        HStack {
                            infoStat("\(store.logs.count)", "Trainings")
                            infoStat("\(store.plans.count)", "Pläne")
                            infoStat("\(store.allExercises.count)", "Übungen")
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .onChange(of: store.settings) { _, s in Reminders.apply(s) }
            .onAppear { refreshStatus() }
            .sheet(isPresented: $adding) { BodyEntryView { store.body.append($0) } }
        }
    }

    private func refreshStatus() {
        geminiStatus = AIService.hasKey(store.settings) ? "eingetragen" : "fehlt"
    }

    private func saveAndTestKey() {
        let input = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let claude = store.settings.aiProvider == "claude"
        let model = store.settings.claudeModel
        if !input.isEmpty {
            if claude { ClaudeClient.shared.apiKey = input } else { GeminiClient.shared.apiKey = input }
            keyInput = ""
        }
        geminiStatus = "teste …"
        Task {
            do {
                let tested: String
                if claude { tested = try await ClaudeClient.shared.test(model: model) } else { tested = try await GeminiClient.shared.test() }
                await MainActor.run { geminiStatus = "✓ \(tested)" }
            } catch {
                await MainActor.run { geminiStatus = (error as? GeminiError).map { e -> String in
                    if case .invalidKey = e { return "ungültig" }
                    if case .network = e { return "keine Verbindung" }
                    return "Fehler"
                } ?? "Fehler" }
            }
        }
    }

    private func infoStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.app(20, .heavy, italic: true))
            Text(label).font(.app(12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct BodyEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: AppStore
    var onSave: (BodyEntry) -> Void
    @State private var date = Date()
    @State private var weight: Double?
    @State private var arm: Double?
    @State private var waist: Double?

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Datum", selection: $date, displayedComponents: .date)
                field("Gewicht (kg)", $weight)
                field("Armumfang (cm)", $arm)
                field("Bauchumfang (cm)", $waist)
                Section {
                    Text("Tipp: Immer morgens nach dem Aufstehen wiegen, dann sind die Werte vergleichbar.")
                        .font(.app(13)).foregroundStyle(.secondary)
                }
            }
            .font(.app(16))
            .navigationTitle("Eintragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        onSave(BodyEntry(date: date, weight: weight, arm: arm, waist: waist)); dismiss()
                    }
                    .disabled(weight == nil && arm == nil && waist == nil)
                }
            }
            .onAppear { weight = store.latestWeight }
        }
    }

    private func field(_ label: String, _ value: Binding<Double?>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("–", value: value, format: .number)
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
        }
    }
}
