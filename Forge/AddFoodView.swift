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

/// Essen eintragen: Foto und/oder Text → KI schätzt → Portion anpassen → speichern.
/// Oder eine frühere Mahlzeit mit einem Tipp wieder eintragen.
struct AddFoodView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var day: Date
    @State var meal: MealType
    /// Zum Bearbeiten eines bestehenden Eintrags.
    var existing: FoodEntry? = nil
    /// Von aussen übernommen (Link von Claude).
    var imported: FoodImport? = nil
    @State private var pasteError = false

    @State private var image: UIImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var text = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var title = ""
    @State private var items: [FoodItem] = []
    /// Ergebnis der KI bei Portion 1×, damit die Portionsknöpfe immer vom Original aus rechnen.
    @State private var baseItems: [FoodItem] = []
    @State private var portion: Double = 1
    @State private var confidence: String?
    @State private var note: String?
    @State private var keyInput = ""
    @State private var hasKey = false
    @State private var showDetails = false
    @State private var manualKcal: Double?
    @State private var manualProtein: Double?
    @State private var manualCarbs: Double?
    @State private var manualFat: Double?

    private var canAnalyze: Bool { image != nil || !text.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Die letzten verschiedenen Mahlzeiten (für «Zuletzt gegessen»).
    private var recent: [FoodEntry] {
        var seen = Set<String>()
        return store.foods.sorted { $0.date > $1.date }.filter { seen.insert($0.title.lowercased()).inserted }.prefix(8).map { $0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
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
                        await MainActor.run { image = img; pickerItem = nil }
                    }
                }
            }
            .onAppear {
                hasKey = AIService.hasKey(store.settings)
                if let e = existing {
                    title = e.title; items = e.items; baseItems = e.items
                    confidence = e.confidence; note = e.note
                    image = FoodPhotos.load(e.photo)
                } else if let imported {
                    useImport(imported)
                }
            }
        }
    }

    // MARK: Mahlzeit

    private var mealPicker: some View {
        HStack(spacing: 8) {
            ForEach(MealType.allCases) { m in
                Button { meal = m } label: {
                    VStack(spacing: 4) {
                        Image(systemName: m.icon).font(.system(size: 15, weight: .bold))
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

    // MARK: Eingabe

    @ViewBuilder private var inputSection: some View {
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: "Zuletzt gegessen", trailing: "1 Tipp")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(recent) { e in
                            Button { useRecent(e) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.title).font(.app(14, .bold)).lineLimit(1)
                                    Text("\(Fmt.number(e.macros.kcal)) kcal").font(.app(12)).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: 170, alignment: .leading)
                                .padding(.horizontal, 14).padding(.vertical, 10)
                                .cardStyle(radius: 14)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }

        // Von Claude geschätzt: Link kopieren und hier einfügen.
        VStack(alignment: .leading, spacing: 8) {
            PasteButton(payloadType: String.self) { strings in
                let found = strings.lazy.compactMap { FoodImport.parse(text: $0) }.first
                DispatchQueue.main.async {
                    if let found { useImport(found) } else { pasteError = true }
                }
            }
            .labelStyle(.titleAndIcon)
            .buttonBorderShape(.capsule)
            .tint(Theme.accent)
            Text(pasteError ? "Kein FORGE-Link gefunden. Kopiere den ganzen Link, der mit forge://essen beginnt."
                            : "Foto an Claude schicken, Link kopieren, hier einfügen.")
                .font(.app(12)).foregroundStyle(pasteError ? Theme.protein : .secondary)
        }

        // Einfaches Formular: Name + Kalorien, Nährwerte optional.
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "Neue Mahlzeit")
            TextField("Was hast du gegessen? z. B. Pasta Bolognese", text: $text)
                .font(.app(17, .bold))
                .padding(14)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
            HStack(spacing: 10) {
                manualField("Kalorien", $manualKcal, highlight: true)
                manualField("Eiweiss (g)", $manualProtein)
            }
            HStack(spacing: 10) {
                manualField("Kohlenh. (g)", $manualCarbs)
                manualField("Fett (g)", $manualFat)
            }
            Text("Tipp: Kalorien stehen auf der Verpackung, meist pro 100 g. Nur Kalorien reicht auch.")
                .font(.app(12)).foregroundStyle(.secondary)
        }
        .padding(16)
        .cardStyle()

        Button { saveManual() } label: { Label("Eintragen", systemImage: "checkmark") }
            .buttonStyle(AccentButtonStyle())
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || (manualKcal ?? 0) <= 0)
            .opacity(text.trimmingCharacters(in: .whitespaces).isEmpty || (manualKcal ?? 0) <= 0 ? 0.45 : 1)
    }

    private func manualField(_ label: String, _ value: Binding<Double?>, highlight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.app(12, .bold)).foregroundStyle(highlight ? Theme.accent : .secondary)
            TextField("–", value: value, format: .number)
                .keyboardType(.decimalPad)
                .font(.app(20, .heavy, italic: true))
                .padding(12)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
        }
        .frame(maxWidth: .infinity)
    }

    private func saveManual() {
        title = text.trimmingCharacters(in: .whitespaces)
        items = [FoodItem(name: title, grams: nil,
                          macros: Macros(kcal: manualKcal ?? 0, protein: manualProtein ?? 0,
                                         carbs: manualCarbs ?? 0, fat: manualFat ?? 0))]
        save()
    }

    @ViewBuilder private var keySetup: some View {
        if store.settings.aiProvider == "claude" {
            Card {
                Label("Claude-Schlüssel fehlt", systemImage: "key.fill").font(.app(15, .bold))
                Text("Unter Profil → Ernährung & KI eintragen, oder dort auf Gemini (gratis) wechseln.")
                    .font(.app(13)).foregroundStyle(.secondary)
            }
        } else {
            Card {
                Label("Einmalig: Gemini-Schlüssel (gratis)", systemImage: "key.fill").font(.app(15, .bold))
                Link("1. Schlüssel bei Google holen ›", destination: URL(string: "https://aistudio.google.com/apikey")!)
                    .font(.app(14, .bold))
                HStack {
                    SecureField("2. Hier einfügen", text: $keyInput)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .padding(12).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                    Button("OK") {
                        GeminiClient.shared.apiKey = keyInput
                        keyInput = ""
                        hasKey = AIService.hasKey(store.settings)
                    }
                    .buttonStyle(AccentButtonStyle(compact: true))
                    .disabled(keyInput.trimmingCharacters(in: .whitespaces).count < 20)
                }
            }
        }
    }

    // MARK: Ergebnis

    @ViewBuilder private var resultSection: some View {
        let total = items.reduce(Macros.zero) { $0 + $1.macros }
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Name der Mahlzeit", text: $title, axis: .vertical)
                        .font(.app(19, .heavy, italic: true))
                    if let c = confidence {
                        Text("Sicherheit: \(c)").font(.app(12, .bold))
                            .foregroundStyle(c == "hoch" ? Theme.accent : (c == "tief" ? Theme.protein : .secondary))
                    }
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Fmt.number(total.kcal)).font(.app(52, .heavy, italic: true)).monospacedDigit()
                Text("kcal").font(.app(16, .bold)).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                macroPill("Eiweiss", total.protein, Theme.protein)
                macroPill("Kohlenh.", total.carbs, Theme.carbs)
                macroPill("Fett", total.fat, Theme.fat)
            }
        }
        .padding(18)
        .background(GlowBackground(color: Theme.accent))

        // Portion: statt Zahlen korrigieren einfach die Menge wählen.
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "Portion")
            HStack(spacing: 8) {
                ForEach([0.5, 0.75, 1.0, 1.5, 2.0], id: \.self) { f in
                    Button { setPortion(f) } label: {
                        Text(f == 1 ? "1×" : f == 0.5 ? "½" : f == 0.75 ? "¾" : f == 1.5 ? "1½" : "2×")
                            .font(.app(16, .bold))
                            .foregroundStyle(portion == f ? Theme.onAccent : .primary)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(portion == f ? Theme.accent : Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        if let note, !note.isEmpty {
            Text(note).font(.app(13)).foregroundStyle(.secondary)
        }

        Button("Sichern") { save() }.buttonStyle(AccentButtonStyle())

        DisclosureGroup(isExpanded: $showDetails) {
            VStack(spacing: 10) {
                ForEach($items) { $item in
                    FoodItemEditor(item: $item) { items.removeAll { $0.id == item.id }; baseItems = items; portion = 1 }
                }
                Button {
                    items.append(FoodItem(name: "", grams: nil, macros: .zero)); baseItems = items; portion = 1
                } label: { Label("Lebensmittel hinzufügen", systemImage: "plus") }
                    .buttonStyle(OutlineButtonStyle())
            }
            .padding(.top, 8)
        } label: {
            Text("Einzelne Lebensmittel (\(items.count)) anpassen").font(.app(15, .bold))
        }
        .tint(.primary)

        if let existing {
            Button("Eintrag löschen", role: .destructive) { store.deleteFood(existing); dismiss() }
                .font(.app(15)).frame(maxWidth: .infinity)
        }
    }

    private func bigTile(_ icon: String, _ label: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.onAccent)
                .frame(width: 58, height: 58).background(Theme.accent, in: Circle())
            Text(label).font(.app(15, .bold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .cardStyle()
    }

    private func macroPill(_ label: String, _ value: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(label).font(.app(12)).foregroundStyle(.secondary)
            }
            Text("\(Int(value.rounded())) g").font(.app(17, .bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Aktionen

    private func setPortion(_ f: Double) {
        portion = f
        items = baseItems.map { b in
            var i = b
            i.grams = b.grams.map { $0 * f }
            i.macros = Macros(kcal: b.macros.kcal * f, protein: b.macros.protein * f, carbs: b.macros.carbs * f, fat: b.macros.fat * f)
            return i
        }
    }

    private func useImport(_ i: FoodImport) {
        pasteError = false
        title = i.title
        items = i.items
        baseItems = i.items
        portion = 1
        confidence = i.confidence
        note = i.note ?? "Von Claude geschätzt. Passe die Portion an, falls nötig."
        if let m = i.meal { meal = m }
    }

    private func useRecent(_ e: FoodEntry) {
        title = e.title
        items = e.items.map { var i = $0; i.id = UUID(); return i }
        baseItems = items
        portion = 1
        confidence = nil
        note = "Wie beim letzten Mal. Passe die Portion an, falls nötig."
    }

    private func analyze() {
        errorText = nil
        loading = true
        let img = image
        let t = text
        let m = meal
        let settings = store.settings
        Task {
            do {
                let r = try await AIService.analyzeFood(image: img, text: t, meal: m, settings: settings)
                await MainActor.run {
                    title = r.title
                    items = r.items.map { FoodItem(name: $0.name, grams: $0.grams,
                                                   macros: Macros(kcal: $0.kcal, protein: $0.protein, carbs: $0.carbs, fat: $0.fat)) }
                    baseItems = items
                    portion = 1
                    confidence = r.confidence
                    note = r.note
                    loading = false
                    if items.isEmpty { errorText = "Nichts erkannt. Beschreib das Essen kurz im Textfeld." }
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
