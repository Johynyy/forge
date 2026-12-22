import PhotosUI
import SwiftUI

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
    /// Kleine Fassung für Listen.
    static func thumbnail(_ name: String?) -> UIImage? {
        guard let name, !name.isEmpty else { return nil }
        return Thumbnails.image(folder.appendingPathComponent(name), side: 220)
    }
    static func delete(_ names: [String]) {
        for n in names where !n.isEmpty { try? FileManager.default.removeItem(at: folder.appendingPathComponent(n)) }
    }
}

// MARK: - Übersicht

struct BodyScanListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var creating = false

    private var scans: [BodyScan] { store.bodyScans.sorted { $0.date > $1.date } }

    private var status: String {
        guard let last = scans.first else { return "Dein erster Check" }
        let next = Calendar.current.date(byAdding: .day, value: 60, to: last.date) ?? last.date
        let days = Calendar.current.dateComponents([.day], from: Date(), to: next).day ?? 0
        return days > 0 ? "Nächster Check in \(days) Tag\(days == 1 ? "" : "en")" : "Zeit für den nächsten Check"
    }

    var body: some View {
        Page(title: "Körper-Check") {
            Card {
                CardTitle(text: status)
                Text("Alle 2 Monate drei Fotos, immer gleich gemacht. Im Vergleich siehst du Veränderungen, die im Spiegel nicht auffallen.")
                    .font(.app(15)).foregroundStyle(Theme.secondary)
                Button { creating = true } label: { Label("Neuen Check machen", systemImage: "camera.fill") }.buttonStyle(PrimaryButtonStyle(height: 52))
                if scans.count >= 2 {
                    NavigationLink { BodyCompareView() } label: { Label("Vorher und nachher vergleichen", systemImage: "rectangle.split.2x1") }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            ForEach(scans) { scan in
                NavigationLink { BodyScanDetailView(scanId: scan.id) } label: { Card(padding: 12) { row(scan) } }.buttonStyle(RowButtonStyle())
            }
            Label("Die Fotos bleiben nur auf diesem iPhone, nicht in der Fotos-App.", systemImage: "lock.fill")
                .font(.app(14)).foregroundStyle(Theme.secondary).padding(.top, 4)
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $creating) { NewBodyScanView() }
        .onAppear { if DemoData.wants("demoNewScan") { creating = true } }
    }

    private func row(_ scan: BodyScan) -> some View {
        HStack(spacing: 8) {
            ForEach(BodyPose.allCases) { pose in
                Group {
                    if let img = BodyPhotos.thumbnail(scan.photo(pose)) { Image(uiImage: img).resizable().scaledToFill() } else { Theme.control }
                }
                .frame(width: 50, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(Fmt.dayFormatter.string(from: scan.date)).font(.app(16, .semibold))
                if let w = scan.weight { Text("\(Fmt.weight(w)) kg").font(.app(14)).foregroundStyle(Theme.secondary) }
            }
            .padding(.leading, 6)
            Spacer(minLength: 0)
            Chevron()
        }
    }
}

// MARK: - Neuer Check

struct NewBodyScanView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var step: BodyPose = .front
    @State private var images: [BodyPose: UIImage] = [:]
    @State private var showCamera = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var failed = false

    private var nextMissing: BodyPose? { BodyPose.allCases.first { images[$0] == nil } }

    var body: some View {
        NavigationStack {
            Page {
                ChoiceRow(options: BodyPose.allCases.map { (value: $0, label: images[$0] == nil ? $0.name : "\($0.name) ✓") },
                          selection: step, height: 44) { step = $0 }
                if let img = images[step] {
                    Image(uiImage: img).resizable().scaledToFit().frame(maxWidth: .infinity).frame(maxHeight: 420)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                } else {
                    Card(spacing: 8) {
                        Image(systemName: step.icon).font(.system(size: 72, weight: .light)).foregroundStyle(Theme.accentText)
                            .frame(maxWidth: .infinity).padding(.vertical, 16).accessibilityHidden(true)
                        Text("Foto \(step.rawValue + 1) von 3: \(step.name)").font(.app(18, .semibold))
                        Text(step.tip).font(.app(15)).foregroundStyle(Theme.secondary)
                    }
                }
                HStack(spacing: 8) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button { showCamera = true } label: { Label("Kamera", systemImage: "camera.fill") }
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) { Label("Aus Fotos", systemImage: "photo") }
                }
                .buttonStyle(SecondaryButtonStyle(height: 52))
                Card(spacing: 10) {
                    CardTitle(text: "Damit der Vergleich stimmt")
                    tip("Gleicher Ort, gleiches Licht, gleiche Kleidung.")
                    tip("Handy auf Brusthöhe, etwa 2 m weg, ganzer Körper im Bild.")
                    tip("Am besten morgens vor dem Essen, nicht direkt nach dem Training.")
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(images.count == 3 ? "Check sichern" : "Mit \(images.count) von 3 Fotos sichern") { save() }
                    .buttonStyle(PrimaryButtonStyle()).disabled(images.isEmpty)
                    .padding(.horizontal, Space.page).padding(.vertical, 8)
                    .background(Theme.background.opacity(0.94))
            }
            .navigationTitle("Körper-Check")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
            .sheet(isPresented: $showCamera) { CameraPicker { setImage($0) }.ignoresSafeArea() }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    await MainActor.run {
                        if let img = data.flatMap(UIImage.init(data:)) { setImage(img) }
                        pickerItem = nil
                    }
                }
            }
            .alert("Fotos konnten nicht gespeichert werden", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: { Text("Wahrscheinlich ist der iPhone-Speicher voll.") }
        }
    }

    private func setImage(_ img: UIImage) {
        images[step] = img
        if let next = nextMissing { step = next }
    }

    private func tip(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.accentText).padding(.top, 3)
            Text(text).font(.app(15)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func save() {
        let names = BodyPose.allCases.map { p in images[p].flatMap { BodyPhotos.save($0) } ?? "" }
        guard names.contains(where: { !$0.isEmpty }) else { failed = true; return }
        store.bodyScans.append(BodyScan(date: Date(), photos: names, weight: store.latestWeight))
        dismiss()
    }
}

// MARK: - Ein Check

struct BodyScanDetailView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let scanId: UUID
    @State private var confirmDelete = false
    @State private var pose: BodyPose = .front

    var body: some View {
        if let scan = store.bodyScans.first(where: { $0.id == scanId }) {
            Page(title: "Körper-Check", subtitle: Fmt.longDayFormatter.string(from: scan.date)) {
                ChoiceRow(options: BodyPose.allCases.map { (value: $0, label: $0.name) }, selection: pose, height: 44) { pose = $0 }
                if let img = BodyPhotos.load(scan.photo(pose)) {
                    Image(uiImage: img).resizable().scaledToFit().frame(maxWidth: .infinity).frame(maxHeight: 460)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                } else {
                    EmptyState(icon: "photo", title: "Kein Foto", text: "Für „\(pose.name)“ wurde kein Foto gemacht.")
                }
                if let w = scan.weight { Card { ValueRow(label: "Gewicht", value: "\(Fmt.weight(w)) kg") } }
                if let a = scan.analysis { analysis(a) }
                if store.bodyScans.count >= 2 {
                    NavigationLink { BodyCompareView() } label: { Label("Vorher und nachher vergleichen", systemImage: "rectangle.split.2x1") }
                        .buttonStyle(PrimaryButtonStyle(height: 52))
                }
                Button("Check löschen") { confirmDelete = true }.buttonStyle(SecondaryButtonStyle(tint: Theme.danger))
            }
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Diesen Check mit allen Fotos löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {
                    BodyPhotos.delete(scan.photos)
                    store.bodyScans.removeAll { $0.id == scan.id }
                    dismiss()
                }
            }
        }
    }

    /// Früher gespeicherte Auswertung.
    private func analysis(_ a: BodyAnalysis) -> some View {
        Card {
            CardTitle(text: "Auswertung", trailing: a.provider)
            if let lo = a.bodyFatLow, let hi = a.bodyFatHigh { ValueRow(label: "Körperfett (geschätzt)", value: "\(Int(lo)) bis \(Int(hi)) %") }
            Text(a.summary).font(.app(15))
            if let c = a.comparison, !c.isEmpty { Text(c).font(.app(15)) }
            list("Stärken", a.strengths)
            list("Noch aufholen", a.weaknesses)
            list("Tipps", a.tips)
        }
    }

    @ViewBuilder private func list(_ title: String, _ items: [String]) -> some View {
        if !items.isEmpty {
            Text(title).font(.app(15, .semibold))
            ForEach(items, id: \.self) { Text("• \($0)").font(.app(15)).foregroundStyle(Theme.secondary) }
        }
    }
}

// MARK: - Vorher / Nachher

struct BodyCompareView: View {
    @EnvironmentObject private var store: AppStore
    @State private var pose: BodyPose = .front
    @State private var split: CGFloat = 0.5
    @State private var beforeId: UUID?
    @State private var afterId: UUID?

    var body: some View {
        let scans = store.bodyScans.sorted { $0.date < $1.date }
        let before = scans.first { $0.id == beforeId } ?? scans.first
        let after = scans.first { $0.id == afterId } ?? scans.last
        Page(title: "Vorher und nachher") {
            ChoiceRow(options: BodyPose.allCases.map { (value: $0, label: $0.name) }, selection: pose, height: 44) { pose = $0 }
            HStack {
                picker("Nachher", scans, after?.id) { afterId = $0 }
                Spacer()
                picker("Vorher", scans, before?.id) { beforeId = $0 }
            }
            if let b = BodyPhotos.load(before?.photo(pose)), let a = BodyPhotos.load(after?.photo(pose)) {
                slider(before: b, after: a)
                Text("Wische über das Bild, um zu vergleichen.").font(.app(14)).foregroundStyle(Theme.secondary)
            } else {
                EmptyState(icon: "photo", title: "Foto fehlt", text: "Für diese Ansicht fehlt eines der beiden Fotos.")
            }
            if let w0 = before?.weight, let w1 = after?.weight {
                Card { ValueRow(label: "Gewicht", value: "\(Fmt.weight(w0)) → \(Fmt.weight(w1)) kg (\(Fmt.signed(w1 - w0)))") }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func picker(_ title: String, _ scans: [BodyScan], _ selected: UUID?, _ select: @escaping (UUID) -> Void) -> some View {
        Menu {
            ForEach(scans) { s in Button(Fmt.dayFormatter.string(from: s.date)) { select(s.id) } }
        } label: {
            Chip(text: "\(title): \(scans.first { $0.id == selected }.map { Fmt.shortDateFormatter.string(from: $0.date) } ?? "–")",
                 icon: "chevron.up.chevron.down")
        }
    }

    private func slider(before: UIImage, after: UIImage) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Image(uiImage: before).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped()
                Image(uiImage: after).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped()
                    .mask(alignment: .leading) { Rectangle().frame(width: geo.size.width * split) }
                Rectangle().fill(Theme.accent).frame(width: 3).offset(x: geo.size.width * split - 1.5)
            }
            .contentShape(Rectangle())
            // Erst ab 10 Punkten seitwärts, damit die Seite weiter gescrollt werden kann.
            .gesture(DragGesture(minimumDistance: 10).onChanged { split = min(1, max(0, $0.location.x / geo.size.width)) })
        }
        .aspectRatio(0.66, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .accessibilityLabel("Vergleich von zwei Fotos")
    }
}
