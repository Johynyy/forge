import SwiftUI
import PhotosUI

// MARK: - Modelle

enum BodyPose: Int, CaseIterable, Identifiable, Codable {
    case front, side, back
    var id: Int { rawValue }
    var name: String {
        switch self {
        case .front: return "Vorne"
        case .side: return "Seite"
        case .back: return "Hinten"
        }
    }
    var tip: String {
        switch self {
        case .front: return "Gerade hinstellen, Arme locker leicht vom Körper weg, Blick zur Kamera."
        case .side: return "Seitlich zur Kamera (linke Schulter vorne), Arme locker hängen lassen."
        case .back: return "Rücken zur Kamera, Arme leicht vom Körper weg. Am besten mit Selbstauslöser oder Hilfe."
        }
    }
    var icon: String {
        switch self {
        case .front: return "figure.stand"
        case .side: return "figure.walk"
        case .back: return "figure.stand.line.dotted.figure.stand"
        }
    }
}

struct BodyAnalysis: Codable, Hashable {
    var bodyFatLow: Double?
    var bodyFatHigh: Double?
    var summary: String
    var strengths: [String]
    var weaknesses: [String]
    var comparison: String?
    var tips: [String]
    var provider: String?

    private enum CodingKeys: String, CodingKey { case bodyFatLow, bodyFatHigh, summary, strengths, weaknesses, comparison, tips, provider }

    /// Tolerant: fehlende Felder werden leer statt die ganze Antwort zu verwerfen.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func num(_ k: CodingKeys) -> Double? {
            if let d = try? c.decode(Double.self, forKey: k) { return d }
            if let s = try? c.decode(String.self, forKey: k) { return Double(s.replacingOccurrences(of: ",", with: ".").filter { $0.isNumber || $0 == "." }) }
            return nil
        }
        bodyFatLow = num(.bodyFatLow)
        bodyFatHigh = num(.bodyFatHigh)
        summary = (try? c.decode(String.self, forKey: .summary)) ?? ""
        strengths = (try? c.decode([String].self, forKey: .strengths)) ?? []
        weaknesses = (try? c.decode([String].self, forKey: .weaknesses)) ?? []
        comparison = try? c.decode(String.self, forKey: .comparison)
        tips = (try? c.decode([String].self, forKey: .tips)) ?? []
        provider = try? c.decode(String.self, forKey: .provider)
    }
}

struct BodyScan: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    /// Dateinamen der Fotos in der Reihenfolge Vorne, Seite, Hinten ("" = fehlt).
    var photos: [String]
    var weight: Double?
    var analysis: BodyAnalysis?

    func photo(_ pose: BodyPose) -> String? {
        photos.indices.contains(pose.rawValue) && !photos[pose.rawValue].isEmpty ? photos[pose.rawValue] : nil
    }
}

/// Körperfotos liegen nur auf diesem iPhone (eigener Ordner, nicht in der Fotos-App).
enum BodyPhotos {
    static var folder: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("body", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    static func save(_ image: UIImage) -> String? {
        guard let data = image.resized(maxSide: 1600).jpegData(compressionQuality: 0.8) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do { try data.write(to: folder.appendingPathComponent(name), options: .completeFileProtection); return name } catch { return nil }
    }
    static func load(_ name: String?) -> UIImage? {
        guard let name, !name.isEmpty else { return nil }
        return UIImage(contentsOfFile: folder.appendingPathComponent(name).path)
    }
    static func delete(_ names: [String]) {
        for n in names where !n.isEmpty { try? FileManager.default.removeItem(at: folder.appendingPathComponent(n)) }
    }
}

// MARK: - Übersicht

struct BodyScanListView: View {
    @EnvironmentObject var store: AppStore
    @State private var creating = false

    private var scans: [BodyScan] { store.bodyScans.sorted { $0.date > $1.date } }

    private var daysUntilNext: Int? {
        guard let last = scans.first else { return nil }
        let next = Calendar.current.date(byAdding: .day, value: 60, to: last.date) ?? last.date
        return Calendar.current.dateComponents([.day], from: Date(), to: next).day
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HeadlineText(text: "Körper-Check", size: 34)
                Text("Alle 2 Monate drei Fotos, immer gleich gemacht. So siehst du deine Veränderung, die man im Spiegel leicht übersieht.")
                    .font(.app(14)).foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 12) {
                    if let d = daysUntilNext {
                        Text(d > 0 ? "NÄCHSTER CHECK IN \(d) TAGEN" : "ZEIT FÜR DEINEN NÄCHSTEN CHECK")
                            .font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                    } else {
                        Text("DEIN ERSTER CHECK").font(.app(12, .bold)).tracking(1.2).foregroundStyle(.secondary)
                    }
                    Button { creating = true } label: { Label("Neuen Körper-Check machen", systemImage: "camera.fill") }
                        .buttonStyle(AccentButtonStyle())
                    if scans.count >= 2 {
                        NavigationLink { BodyCompareView() } label: {
                            Label("Vorher / Nachher vergleichen", systemImage: "rectangle.split.2x1")
                                .font(.app(16, .bold)).frame(maxWidth: .infinity).padding(.vertical, 14)
                                .overlay(Capsule().stroke(Color.primary.opacity(0.25), lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
                .background(GlowBackground(color: Theme.fat))

                ForEach(scans) { scan in
                    NavigationLink { BodyScanDetailView(scanId: scan.id) } label: { row(scan) }
                        .buttonStyle(.plain)
                }

                Label("Die Fotos bleiben nur auf diesem iPhone. Sie landen nicht in deiner Fotos-App und nicht auf GitHub.", systemImage: "lock.fill")
                    .font(.app(12)).foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .screenBackground()
        .sheet(isPresented: $creating) { NewBodyScanView() }
    }

    private func row(_ scan: BodyScan) -> some View {
        HStack(spacing: 12) {
            ForEach(BodyPose.allCases) { pose in
                Group {
                    if let img = BodyPhotos.load(scan.photo(pose)) {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else {
                        Color.primary.opacity(0.06)
                    }
                }
                .frame(width: 52, height: 70)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(Fmt.dayFormatter.string(from: scan.date)).font(.app(16, .bold))
                if let w = scan.weight { Text("\(Fmt.weight(w)) kg").font(.app(13)).foregroundStyle(.secondary) }
                if let a = scan.analysis, let lo = a.bodyFatLow, let hi = a.bodyFatHigh {
                    Text("KFA ca. \(Int(lo))–\(Int(hi)) %").font(.app(13, .bold))
                }
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }
        .padding(12)
        .cardStyle()
    }
}

// MARK: - Neuer Check

struct NewBodyScanView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var step: BodyPose = .front
    @State private var images: [BodyPose: UIImage] = [:]
    @State private var showCamera = false
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 8) {
                        ForEach(BodyPose.allCases) { p in
                            VStack(spacing: 6) {
                                Capsule().fill(images[p] != nil ? Theme.accent : (p == step ? Color.primary : Color.primary.opacity(0.15)))
                                    .frame(height: 5)
                                Text(p.name).font(.app(12, .bold)).foregroundStyle(p == step ? .primary : .secondary)
                            }
                            .onTapGesture { step = p }
                        }
                    }

                    if let img = images[step] {
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(maxWidth: .infinity).frame(maxHeight: 420)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    } else {
                        VStack(spacing: 14) {
                            Image(systemName: step.icon).font(.system(size: 90, weight: .light))
                                .foregroundStyle(Theme.accent)
                            Text("Foto \(step.rawValue + 1) von 3: \(step.name)").font(.app(20, .heavy, italic: true))
                            Text(step.tip).font(.app(14)).multilineTextAlignment(.center).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 30)
                        .cardStyle()
                    }

                    Card {
                        SectionTitle(text: "Damit der Vergleich funktioniert")
                        tip("Gleiches Licht, gleicher Ort (z. B. Badezimmer, Licht an).")
                        tip("Gleiche Kleidung: Shorts, Oberkörper frei.")
                        tip("Handy auf Brusthöhe, ca. 2 m Abstand, ganzer Körper im Bild.")
                        tip("Morgens, vor dem Essen. Nicht direkt nach dem Training (aufgepumpt).")
                    }

                    HStack(spacing: 12) {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button { showCamera = true } label: { Label("Kamera", systemImage: "camera.fill") }
                                .buttonStyle(AccentButtonStyle())
                        }
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Label("Galerie", systemImage: "photo")
                                .font(.app(17, .bold)).frame(maxWidth: .infinity).padding(.vertical, 16)
                                .overlay(Capsule().stroke(Color.primary.opacity(0.25), lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                    }

                    if images.count == 3 {
                        Button("Körper-Check speichern") { save() }.buttonStyle(AccentButtonStyle())
                    } else if images[step] != nil, let next = BodyPose.allCases.first(where: { images[$0] == nil }) {
                        Button("Weiter zu \(next.name)") { step = next }.buttonStyle(OutlineButtonStyle())
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Körper-Check")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                if !images.isEmpty {
                    ToolbarItem(placement: .confirmationAction) { Button("Sichern") { save() }.bold() }
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { setImage($0) }.ignoresSafeArea()
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        await MainActor.run { setImage(img); pickerItem = nil }
                    }
                }
            }
        }
    }

    private func setImage(_ img: UIImage) {
        images[step] = img
        if let next = BodyPose.allCases.first(where: { images[$0] == nil }) { step = next }
    }

    private func tip(_ t: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
            Text(t).font(.app(14)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func save() {
        let names = BodyPose.allCases.map { p in images[p].flatMap { BodyPhotos.save($0) } ?? "" }
        store.bodyScans.append(BodyScan(date: Date(), photos: names, weight: store.latestWeight))
        dismiss()
    }
}

// MARK: - Detail + KI-Analyse

struct BodyScanDetailView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let scanId: UUID
    @State private var loading = false
    @State private var errorText: String?
    @State private var confirmGemini = false
    @State private var confirmDelete = false
    @State private var pose: BodyPose = .front

    private var scan: BodyScan? { store.bodyScans.first { $0.id == scanId } }
    private var previous: BodyScan? {
        guard let s = scan else { return nil }
        return store.bodyScans.filter { $0.date < s.date }.sorted { $0.date > $1.date }.first
    }

    var body: some View {
        ScrollView {
            if let scan {
                VStack(alignment: .leading, spacing: 16) {
                    Text(Fmt.dayFormatter.string(from: scan.date).uppercased()).font(.app(13, .bold)).foregroundStyle(.secondary)
                    HeadlineText(text: "Körper-Check", size: 32)
                    Picker("", selection: $pose) {
                        ForEach(BodyPose.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if let img = BodyPhotos.load(scan.photo(pose)) {
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(maxWidth: .infinity).frame(maxHeight: 460)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    } else {
                        Text("Kein Foto für «\(pose.name)».").font(.app(14)).foregroundStyle(.secondary)
                    }

                    if let a = scan.analysis {
                        analysisCard(a)
                    } else {
                        Card {
                            Label("KI-Analyse", systemImage: "sparkles").font(.app(17, .bold))
                            Text("\(AIService.name(store.settings)) schätzt deinen Körperfettanteil, nennt Stärken und Muskeln, die noch aufholen sollten\(previous != nil ? ", und vergleicht mit deinem letzten Check" : "").")
                                .font(.app(13)).foregroundStyle(.secondary)
                            if store.settings.aiProvider == "gemini" {
                                Label("Gemini gratis: Google darf diese Fotos laut seinen Bedingungen zur Verbesserung nutzen, auch Menschen können sie sehen. Für Körperfotos empfehle ich Claude oder keine KI.", systemImage: "exclamationmark.shield.fill")
                                    .font(.app(12, .bold)).foregroundStyle(.orange)
                            }
                            if let errorText { Text(errorText).font(.app(13, .bold)).foregroundStyle(Theme.danger) }
                            Button {
                                if store.settings.aiProvider == "gemini" { confirmGemini = true } else { analyze() }
                            } label: {
                                HStack {
                                    if loading { ProgressView().tint(Theme.onAccent) }
                                    Text(loading ? "Analysiere …" : "Mit KI analysieren")
                                }
                            }
                            .buttonStyle(AccentButtonStyle())
                            .disabled(loading || !AIService.hasKey(store.settings))
                            if !AIService.hasKey(store.settings) {
                                Text("Zuerst unter Profil → Ernährung & KI einen Schlüssel eintragen.").font(.app(12)).foregroundStyle(.secondary)
                            }
                        }
                    }

                    Button("Check löschen", role: .destructive) { confirmDelete = true }
                        .font(.app(15)).frame(maxWidth: .infinity)
                }
                .padding(20)
            }
        }
        .screenBackground()
        .confirmationDialog("Fotos an Google Gemini (gratis) senden?", isPresented: $confirmGemini, titleVisibility: .visible) {
            Button("Trotzdem senden") { analyze() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Im Gratis-Tarif darf Google Eingaben zur Verbesserung seiner Dienste verwenden.")
        }
        .confirmationDialog("Diesen Körper-Check mit allen Fotos löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                if let s = scan { BodyPhotos.delete(s.photos); store.bodyScans.removeAll { $0.id == s.id } }
                dismiss()
            }
        }
    }

    private func analysisCard(_ a: BodyAnalysis) -> some View {
        Card {
            HStack {
                SectionTitle(text: "KI-Analyse")
                Spacer()
                if let p = a.provider { Text(p).font(.app(12)).foregroundStyle(.secondary).padding(.top, 8) }
            }
            if let lo = a.bodyFatLow, let hi = a.bodyFatHigh {
                BigNumber(value: "\(Int(lo))–\(Int(hi))", unit: "% Körperfett (geschätzt)", size: 34)
            }
            Text(a.summary).font(.app(15))
            if let c = a.comparison, !c.isEmpty {
                SectionTitle(text: "Seit dem letzten Check")
                Text(c).font(.app(14))
            }
            listBlock("Stärken", a.strengths, "arrow.up.circle.fill", Theme.accent)
            listBlock("Noch aufholen", a.weaknesses, "target", Theme.protein)
            listBlock("Tipps", a.tips, "lightbulb.fill", Theme.carbs)
            Text("Schätzung aus Fotos, Genauigkeit etwa ±3–5 %. Licht, Pose und Pump verändern das Ergebnis.")
                .font(.app(11)).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func listBlock(_ title: String, _ items: [String], _ icon: String, _ color: Color) -> some View {
        if !items.isEmpty {
            SectionTitle(text: title)
            ForEach(items, id: \.self) { t in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: icon).foregroundStyle(color)
                    Text(t).font(.app(14)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func analyze() {
        guard let scan else { return }
        loading = true
        errorText = nil
        var images: [UIImage] = BodyPose.allCases.compactMap { BodyPhotos.load(scan.photo($0)) }
        let hasPrev = previous.flatMap { BodyPhotos.load($0.photo(.front)) } != nil
        if let prev = previous, let img = BodyPhotos.load(prev.photo(.front)) { images.append(img) }
        let prompt = """
        Du bist ein erfahrener Bodybuilding-Coach. Die Person trainiert für Muskelaufbau (Hardgainer, Fokus: breiter Oberkörper, Arme, Schultern, Rücken).
        Die ersten Bilder zeigen den aktuellen Körper (vorne, seitlich, hinten)\(hasPrev ? ". Das LETZTE Bild ist das Frontfoto vom vorherigen Check, zum Vergleich" : "").
        Gewicht aktuell: \(scan.weight.map { "\(Fmt.weight($0)) kg" } ?? "unbekannt").

        Aufgaben:
        - Schätze den Körperfettanteil als Bereich (bodyFatLow, bodyFatHigh in Prozent).
        - summary: 2–3 Sätze, ehrlich und motivierend, auf Deutsch (Schweizer Schreibweise, kein ß).
        - strengths: 2–4 Muskelgruppen/Merkmale, die gut entwickelt sind.
        - weaknesses: 2–4 Muskelgruppen, die im Verhältnis zurückliegen.
        - comparison: \(hasPrev ? "sichtbare Veränderungen zum vorherigen Check, 1–3 Sätze" : "leerer Text")
        - tips: 2–4 konkrete Trainings- oder Ernährungstipps.
        Keine medizinischen Aussagen. Wenn die Fotos ungeeignet sind, sag das in summary.

        Antworte NUR mit JSON in diesem Format:
        {"bodyFatLow": 12, "bodyFatHigh": 15, "summary": "…", "strengths": ["…"], "weaknesses": ["…"], "comparison": "…", "tips": ["…"]}
        """
        let settings = store.settings
        Task {
            do {
                let text = try await AIService.ask(prompt: prompt, images: images, settings: settings)
                var result = try AIService.decodeJSON(BodyAnalysis.self, from: text)
                result.provider = AIService.name(settings)
                await MainActor.run {
                    if let i = store.bodyScans.firstIndex(where: { $0.id == scanId }) { store.bodyScans[i].analysis = result }
                    loading = false
                }
            } catch {
                await MainActor.run { errorText = error.localizedDescription; loading = false }
            }
        }
    }
}

// MARK: - Vorher / Nachher

struct BodyCompareView: View {
    @EnvironmentObject var store: AppStore
    @State private var pose: BodyPose = .front
    @State private var split: CGFloat = 0.5
    @State private var beforeId: UUID?
    @State private var afterId: UUID?

    private var scans: [BodyScan] { store.bodyScans.sorted { $0.date < $1.date } }

    var body: some View {
        let before = scans.first { $0.id == beforeId } ?? scans.first
        let after = scans.first { $0.id == afterId } ?? scans.last
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HeadlineText(text: "Vorher / Nachher", size: 30)
                Picker("", selection: $pose) { ForEach(BodyPose.allCases) { Text($0.name).tag($0) } }
                    .pickerStyle(.segmented)
                HStack {
                    Picker("Vorher", selection: Binding(get: { before?.id }, set: { beforeId = $0 })) {
                        ForEach(scans) { Text(Fmt.dayFormatter.string(from: $0.date)).tag(Optional($0.id)) }
                    }
                    Spacer()
                    Picker("Nachher", selection: Binding(get: { after?.id }, set: { afterId = $0 })) {
                        ForEach(scans) { Text(Fmt.dayFormatter.string(from: $0.date)).tag(Optional($0.id)) }
                    }
                }
                .font(.app(14))

                if let b = BodyPhotos.load(before?.photo(pose)), let a = BodyPhotos.load(after?.photo(pose)) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Image(uiImage: b).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped()
                            Image(uiImage: a).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped()
                                .mask(alignment: .leading) { Rectangle().frame(width: geo.size.width * split) }
                            Rectangle().fill(Theme.accent).frame(width: 3).offset(x: geo.size.width * split - 1.5)
                            HStack {
                                Text("NACHHER").padding(6).background(.black.opacity(0.6), in: Capsule())
                                Spacer()
                                Text("VORHER").padding(6).background(.black.opacity(0.6), in: Capsule())
                            }
                            .font(.system(size: 11, weight: .heavy)).foregroundStyle(.white)
                            .padding(10).frame(maxHeight: .infinity, alignment: .top)
                        }
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                            split = min(1, max(0, v.location.x / geo.size.width))
                        })
                    }
                    .aspectRatio(0.66, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    Text("Über das Bild wischen, um zwischen vorher und nachher zu wechseln.")
                        .font(.app(12)).foregroundStyle(.secondary)
                    if let w0 = before?.weight, let w1 = after?.weight {
                        Text("Gewicht: \(Fmt.weight(w0)) → \(Fmt.weight(w1)) kg (\(w1 - w0 >= 0 ? "+" : "")\(Fmt.weight(((w1 - w0) * 10).rounded() / 10)) kg)")
                            .font(.app(15, .bold))
                    }
                } else {
                    Text("Für diese Ansicht fehlt ein Foto.").font(.app(14)).foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
        .screenBackground()
    }
}
