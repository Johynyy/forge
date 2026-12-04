import SwiftUI
import PhotosUI

/// Kamera (UIKit) für SwiftUI.
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ p: CameraPicker) { parent = p }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { parent.onImage(img) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

enum FoodInputMode: String, CaseIterable, Identifiable {
    case photo, text, both
    var id: String { rawValue }
    var name: String {
        switch self {
        case .photo: return "Foto"
        case .text: return "Text"
        case .both: return "Foto + Text"
        }
    }
    var icon: String {
        switch self {
        case .photo: return "camera.fill"
        case .text: return "text.alignleft"
        case .both: return "camera.badge.ellipsis"
        }
    }
    var needsPhoto: Bool { self != .text }
    var needsText: Bool { self != .photo }
}

/// Essen eintragen: Foto, Text oder beides → KI schätzt → du prüfst → speichern.
struct AddFoodView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var day: Date
    @State var meal: MealType
    /// Zum Bearbeiten eines bestehenden Eintrags.
    var existing: FoodEntry? = nil

    @State private var mode: FoodInputMode = .photo
    @State private var image: UIImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var text = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var title = ""
    @State private var items: [FoodItem] = []
    @State private var confidence: String?
    @State private var note: String?
    @State private var keyInput = ""
    @State private var hasKey = false

    private var canAnalyze: Bool {
        (!mode.needsPhoto || image != nil) && (!mode.needsText || !text.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    mealPicker

                    if items.isEmpty && existing == nil {
                        inputSection
                    } else {
                        resultSection
                    }
                }
                .padding(20)
            }
            .screenBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(existing == nil ? "Essen eintragen" : "Eintrag bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                if !items.isEmpty {
                    ToolbarItem(placement: .confirmationAction) { Button("Sichern") { save() }.bold() }
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { image = $0 }.ignoresSafeArea()
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        await MainActor.run { image = img }
                    }
                }
            }
            .onAppear {
                hasKey = AIService.hasKey(store.settings)
                if let e = existing {
                    title = e.title; items = e.items; confidence = e.confidence; note = e.note
                    image = FoodPhotos.load(e.photo)
                }
            }
        }
    }

    // MARK: Teile

    private var mealPicker: some View {
        HStack(spacing: 8) {
            ForEach(MealType.allCases) { m in
                Button { meal = m } label: {
                    VStack(spacing: 4) {
                        Image(systemName: m.icon).font(.system(size: 16, weight: .bold))
                        Text(m == .fruehstueck ? "Früh" : m == .mittag ? "Mittag" : m == .abend ? "Abend" : "Snack")
                            .font(.app(12, .bold))
                    }
                    .foregroundStyle(meal == m ? Theme.onAccent : .primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(meal == m ? Theme.accent : Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private var inputSection: some View {
        if !hasKey {
            if store.settings.aiProvider == "claude" {
                Card {
                    Label("Claude-Schlüssel fehlt", systemImage: "key.fill").font(.app(16, .bold))
                    Text("Trag deinen Claude-API-Schlüssel unter Profil → Ernährung & KI ein, oder wechsle dort zu Gemini (gratis).")
                        .font(.app(13)).foregroundStyle(.secondary)
                }
            } else {
                keyCard
            }
        }

        Picker("", selection: $mode) {
            ForEach(FoodInputMode.allCases) { Label($0.name, systemImage: $0.icon).tag($0) }
        }
        .pickerStyle(.segmented)

        if mode.needsPhoto {
            if let image {
                Image(uiImage: image)
                    .resizable().scaledToFill()
                    .frame(maxWidth: .infinity).frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Button { self.image = nil } label: {
                            Image(systemName: "xmark").font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white).frame(width: 30, height: 30).background(.black.opacity(0.6), in: Circle())
                        }
                        .padding(10)
                    }
            } else {
                HStack(spacing: 12) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button { showCamera = true } label: { bigTile("camera.fill", "Foto machen") }.buttonStyle(.plain)
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) { bigTile("photo.on.rectangle", "Aus Galerie") }
                        .buttonStyle(.plain)
                }
            }
        }

        if mode.needsText {
            VStack(alignment: .leading, spacing: 6) {
                TextField(mode == .text ? "z. B. 3 Eier, 2 Scheiben Brot mit Butter, 1 Glas Milch" : "z. B. grosse Portion, mit Olivenöl gekocht",
                          text: $text, axis: .vertical)
                    .lineLimit(3...6)
                    .font(.app(16))
                    .padding(14)
                    .cardStyle(radius: 16)
                Text("Je genauer die Mengen, desto genauer die Schätzung.").font(.app(12)).foregroundStyle(.secondary)
            }
        }

        if let errorText {
            Label(errorText, systemImage: "exclamationmark.triangle.fill")
                .font(.app(14, .bold)).foregroundStyle(Theme.danger)
        }

        Button { analyze() } label: {
            HStack(spacing: 8) {
                if loading { ProgressView().tint(Theme.onAccent) } else { Image(systemName: "sparkles") }
                Text(loading ? "\(AIService.name(store.settings)) schätzt …" : "Mit KI schätzen")
            }
        }
        .buttonStyle(AccentButtonStyle())
        .disabled(!canAnalyze || loading || !hasKey)
        .opacity(!canAnalyze || !hasKey ? 0.5 : 1)

        Button("Ohne KI manuell eintragen") {
            title = text.isEmpty ? "Mahlzeit" : text
            items = [FoodItem(name: text.isEmpty ? "Lebensmittel" : text, grams: nil, macros: .zero)]
        }
        .font(.app(14, .bold))
        .frame(maxWidth: .infinity)
    }

    private var keyCard: some View {
        Card {
            Label("Gemini einrichten (einmalig)", systemImage: "key.fill").font(.app(16, .bold))
            Text("1. Öffne aistudio.google.com/apikey und melde dich mit deinem Google-Konto an.\n2. «Create API key» tippen und den Schlüssel kopieren.\n3. Hier einfügen. Er wird nur sicher auf diesem iPhone gespeichert.")
                .font(.app(13)).foregroundStyle(.secondary)
            Link("Google AI Studio öffnen", destination: URL(string: "https://aistudio.google.com/apikey")!)
                .font(.app(14, .bold))
            SecureField("API-Schlüssel einfügen", text: $keyInput)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .padding(12).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
            Button("Speichern") {
                GeminiClient.shared.apiKey = keyInput
                keyInput = ""
                hasKey = GeminiClient.shared.hasKey
            }
            .buttonStyle(AccentButtonStyle(compact: true))
            .disabled(keyInput.trimmingCharacters(in: .whitespaces).count < 20)
        }
    }

    @ViewBuilder private var resultSection: some View {
        if let image {
            Image(uiImage: image).resizable().scaledToFill()
                .frame(maxWidth: .infinity).frame(height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        let total = items.reduce(Macros.zero) { $0 + $1.macros }
        Card {
            TextField("Name der Mahlzeit", text: $title).font(.app(20, .heavy, italic: true))
            HStack(alignment: .firstTextBaseline) {
                BigNumber(value: Fmt.number(total.kcal), unit: "kcal", size: 36)
                Spacer()
                if let c = confidence {
                    Chip(text: "Sicherheit: \(c)", filled: c == "hoch")
                }
            }
            HStack(spacing: 14) {
                macroPill("Eiweiss", total.protein, Theme.protein)
                macroPill("Kohlenh.", total.carbs, Theme.carbs)
                macroPill("Fett", total.fat, Theme.fat)
            }
            if let note, !note.isEmpty {
                Text(note).font(.app(13)).foregroundStyle(.secondary)
            }
        }

        SectionTitle(text: "Lebensmittel", trailing: "antippen zum Anpassen")
        ForEach($items) { $item in
            FoodItemEditor(item: $item) { items.removeAll { $0.id == item.id } }
        }
        Button {
            items.append(FoodItem(name: "", grams: nil, macros: .zero))
        } label: { Label("Lebensmittel hinzufügen", systemImage: "plus") }
            .buttonStyle(OutlineButtonStyle())

        Text("KI-Schätzungen liegen oft 20–30 % daneben. Passe Mengen an, wenn du sie kennst.")
            .font(.app(12)).foregroundStyle(.secondary)

        Button("Sichern") { save() }.buttonStyle(AccentButtonStyle())

        if let existing {
            Button("Eintrag löschen", role: .destructive) { store.deleteFood(existing); dismiss() }
                .font(.app(15)).frame(maxWidth: .infinity)
        }
    }

    private func bigTile(_ icon: String, _ label: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.onAccent)
                .frame(width: 56, height: 56).background(Theme.accent, in: Circle())
            Text(label).font(.app(15, .bold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .cardStyle()
    }

    private func macroPill(_ label: String, _ value: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(label).font(.app(12)).foregroundStyle(.secondary)
            }
            Text("\(Int(value.rounded())) g").font(.app(16, .bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Aktionen

    private func analyze() {
        errorText = nil
        loading = true
        let img = mode.needsPhoto ? image : nil
        let t = mode.needsText ? text : ""
        let m = meal
        Task {
            do {
                let r = try await AIService.analyzeFood(image: img, text: t, meal: m, settings: store.settings)
                await MainActor.run {
                    title = r.title
                    items = r.items.map { FoodItem(name: $0.name, grams: $0.grams,
                                                   macros: Macros(kcal: $0.kcal, protein: $0.protein, carbs: $0.carbs, fat: $0.fat)) }
                    confidence = r.confidence
                    note = r.note
                    loading = false
                }
            } catch {
                await MainActor.run {
                    errorText = error.localizedDescription
                    loading = false
                }
            }
        }
    }

    private func save() {
        var photoName = existing?.photo
        if existing == nil, let image { photoName = FoodPhotos.save(image) }
        let date: Date = {
            if let e = existing { return e.date }
            if Calendar.current.isDateInToday(day) { return Date() }
            return Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        }()
        let entry = FoodEntry(id: existing?.id ?? UUID(), date: date, meal: meal,
                              title: title.isEmpty ? (items.first?.name ?? "Mahlzeit") : title,
                              items: items.filter { !$0.name.isEmpty || $0.macros.kcal > 0 },
                              photo: photoName, note: note, confidence: confidence)
        store.saveFood(entry)
        dismiss()
    }
}

/// Ein Lebensmittel bearbeiten (Name, Menge, Nährwerte).
struct FoodItemEditor: View {
    @Binding var item: FoodItem
    var onDelete: () -> Void
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name.isEmpty ? "Neues Lebensmittel" : item.name).font(.app(16, .bold))
                        Text("\(item.grams.map { "\(Int($0)) g · " } ?? "")\(Int(item.macros.kcal)) kcal · E \(Int(item.macros.protein)) · K \(Int(item.macros.carbs)) · F \(Int(item.macros.fat))")
                            .font(.app(12)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            if expanded {
                TextField("Name", text: $item.name).font(.app(16))
                    .padding(10).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                HStack {
                    numberField("Menge (g)", Binding(get: { item.grams ?? 0 }, set: { newValue in
                        // Nährwerte proportional mitskalieren, wenn die Menge geändert wird.
                        if let old = item.grams, old > 0, newValue > 0 {
                            let f = newValue / old
                            item.macros = Macros(kcal: item.macros.kcal * f, protein: item.macros.protein * f,
                                                 carbs: item.macros.carbs * f, fat: item.macros.fat * f)
                        }
                        item.grams = newValue > 0 ? newValue : nil
                    }))
                    numberField("kcal", $item.macros.kcal)
                }
                HStack {
                    numberField("Eiweiss", $item.macros.protein)
                    numberField("Kohlenh.", $item.macros.carbs)
                    numberField("Fett", $item.macros.fat)
                }
                Text("Änderst du die Menge, passen sich die Nährwerte automatisch an.")
                    .font(.app(11)).foregroundStyle(.secondary)
                Button("Entfernen", role: .destructive, action: onDelete).font(.app(14, .bold))
            }
        }
        .padding(14)
        .cardStyle(radius: 18)
    }

    private func numberField(_ label: String, _ value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.app(11)).foregroundStyle(.secondary)
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .font(.app(16, .bold))
                .padding(8).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}
