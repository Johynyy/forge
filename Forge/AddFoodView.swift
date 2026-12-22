import SwiftUI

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

/// Essen eintragen: eine frühere Mahlzeit antippen, einen Link von Claude einfügen oder Name und Kalorien tippen.
struct AddFoodView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let day: Date
    @State var meal: MealType
    /// Zum Bearbeiten eines bestehenden Eintrags.
    var existing: FoodEntry? = nil
    /// Von aussen übernommen (Link von Claude).
    var imported: FoodImport? = nil

    @State private var loaded = false
    @State private var title = ""
    @State private var items: [FoodItem] = []
    /// Nährwerte bei Portion 1, damit die Portionsknöpfe immer vom Original aus rechnen.
    @State private var baseItems: [FoodItem] = []
    @State private var portion = 1.0
    @State private var confidence: String?
    @State private var note: String?
    @State private var image: UIImage?

    @State private var name = ""
    @State private var kcal: Double?
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var pasteError = false
    @State private var confirmDelete = false

    private var choosing: Bool { items.isEmpty && existing == nil }
    private var canSave: Bool {
        choosing ? !name.trimmingCharacters(in: .whitespaces).isEmpty && (kcal ?? 0) > 0 : !items.isEmpty
    }

    /// Die letzten verschiedenen Mahlzeiten.
    private var recent: [FoodEntry] {
        var seen = Set<String>()
        return Array(store.foods.sorted { $0.date > $1.date }.filter { seen.insert($0.title.lowercased()).inserted }.prefix(6))
    }

    var body: some View {
        NavigationStack {
            Page {
                ChoiceRow(options: [(MealType.fruehstueck, "Früh"), (.mittag, "Mittag"), (.abend, "Abend"), (.snack, "Snack")],
                          selection: meal) { meal = $0 }
                if choosing { input } else { result }
            }
            .safeAreaInset(edge: .bottom) {
                Button(existing == nil ? "Eintragen" : "Sichern") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!canSave)
                    .padding(.horizontal, Space.page).padding(.vertical, 8)
                    .background(Theme.background.opacity(0.94))
            }
            .navigationTitle(existing == nil ? "Essen eintragen" : "Eintrag bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
            .onAppear(perform: load)
        }
    }

    // MARK: Eingabe

    @ViewBuilder private var input: some View {
        if !recent.isEmpty {
            Card(spacing: 2) {
                CardTitle(text: "Zuletzt gegessen").padding(.bottom, 4)
                ForEach(recent) { e in
                    Button { use(e.title, e.items.map { var i = $0; i.id = UUID(); return i }) } label: {
                        HStack(spacing: 12) {
                            Text(e.title).font(.app(16)).lineLimit(1)
                            Spacer(minLength: 8)
                            Text("\(Fmt.number(e.macros.kcal)) kcal").font(.app(15)).monospacedDigit().foregroundStyle(Theme.secondary)
                            Image(systemName: "plus").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.accentText)
                        }
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(RowButtonStyle())
                }
            }
        }
        Card {
            CardTitle(text: "Neue Mahlzeit")
            TextField("Was hast du gegessen?", text: $name).font(.app(17)).padding(.horizontal, 14).frame(minHeight: 50).control()
            NumberField(label: "Kalorien", unit: "kcal", value: $kcal, decimals: false)
            NumberField(label: "Eiweiss", unit: "g", value: $protein)
            NumberField(label: "Kohlenhydrate", unit: "g", value: $carbs)
            NumberField(label: "Fett", unit: "g", value: $fat)
            Text("Nur Name und Kalorien sind nötig. Auf der Packung stehen sie meist pro 100 g.")
                .font(.app(14)).foregroundStyle(Theme.secondary)
        }
        Card {
            CardTitle(text: "Von Claude schätzen lassen")
            Text("Schick Claude ein Foto vom Essen, kopiere den Link aus der Antwort und füge ihn hier ein.")
                .font(.app(14)).foregroundStyle(Theme.secondary)
            PasteButton(payloadType: String.self) { strings in
                let found = strings.lazy.compactMap { FoodImport.parse(text: $0) }.first
                DispatchQueue.main.async { if let found { use(found) } else { pasteError = true } }
            }
            .buttonBorderShape(.capsule)
            .tint(Color(red: 0.16, green: 0.30, blue: 0.08))
            if pasteError {
                Text("Kein FORGE-Link gefunden. Kopiere den ganzen Link, er beginnt mit forge://essen.")
                    .font(.app(14)).foregroundStyle(Theme.warning)
            }
        }
    }

    // MARK: Ergebnis

    @ViewBuilder private var result: some View {
        let total = items.reduce(Macros.zero) { $0 + $1.macros }
        Card(spacing: 14) {
            HStack(spacing: 14) {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill().frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                TextField("Name der Mahlzeit", text: $title, axis: .vertical).font(.app(19, .semibold))
            }
            Stat(value: Fmt.number(total.kcal), unit: "kcal", label: confidence.map { "Schätzung, Sicherheit \($0)" } ?? "insgesamt", size: 48)
            HStack {
                Stat(value: "\(Int(total.protein.rounded()))", unit: "g", label: "Eiweiss")
                Stat(value: "\(Int(total.carbs.rounded()))", unit: "g", label: "Kohlenhydrate")
                Stat(value: "\(Int(total.fat.rounded()))", unit: "g", label: "Fett")
            }
        }
        Card {
            CardTitle(text: "Wie viel davon?")
            ChoiceRow(options: [(0.5, "½"), (0.75, "¾"), (1, "1"), (1.5, "1½"), (2, "2")], selection: portion) { setPortion($0) }
            if let note, !note.isEmpty { Text(note).font(.app(14)).foregroundStyle(Theme.secondary) }
        }
        SectionTitle(text: "Lebensmittel", trailing: "\(items.count)")
        ForEach($items) { $item in
            FoodItemEditor(item: $item) { items.removeAll { $0.id == item.id }; rebase() }
        }
        Button { items.append(FoodItem(name: "", grams: nil, macros: .zero)); rebase() } label: {
            Label("Lebensmittel hinzufügen", systemImage: "plus")
        }
        .buttonStyle(SecondaryButtonStyle())
        if existing != nil {
            Button("Eintrag löschen") { confirmDelete = true }.buttonStyle(SecondaryButtonStyle(tint: Theme.danger))
                .confirmationDialog("Diesen Eintrag löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Löschen", role: .destructive) { if let existing { store.deleteFood(existing) }; dismiss() }
                }
        }
    }

    // MARK: Aktionen

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = existing {
            title = e.title; items = e.items; baseItems = e.items
            confidence = e.confidence; note = e.note
            image = FoodPhotos.load(e.photo)
        } else if let imported {
            use(imported)
        }
    }

    private func use(_ title: String, _ items: [FoodItem], confidence: String? = nil, note: String? = nil) {
        withAnimation(.easeOut(duration: 0.2)) {
            self.title = title
            self.items = items
            baseItems = items
            portion = 1
            self.confidence = confidence
            self.note = note
        }
    }

    private func use(_ i: FoodImport) {
        pasteError = false
        use(i.title, i.items, confidence: i.confidence, note: i.note ?? "Von Claude geschätzt.")
        if let m = i.meal { meal = m }
    }

    private func rebase() { baseItems = items; portion = 1 }

    private func setPortion(_ f: Double) {
        // Zwischendurch von Hand geändert? Dann zählt das als neue Grundlage.
        if items != scaled(baseItems, portion) { baseItems = scaled(items, 1 / portion) }
        portion = f
        items = scaled(baseItems, f)
    }

    private func scaled(_ list: [FoodItem], _ f: Double) -> [FoodItem] {
        list.map { b in
            var i = b
            i.grams = b.grams.map { $0 * f }
            i.macros = Macros(kcal: b.macros.kcal * f, protein: b.macros.protein * f, carbs: b.macros.carbs * f, fat: b.macros.fat * f)
            return i
        }
    }

    private func save() {
        if choosing {
            title = name.trimmingCharacters(in: .whitespaces)
            items = [FoodItem(name: title, grams: nil,
                              macros: Macros(kcal: kcal ?? 0, protein: protein ?? 0, carbs: carbs ?? 0, fat: fat ?? 0))]
        }
        let date: Date
        if let existing { date = existing.date }
        else if Calendar.current.isDateInToday(day) { date = Date() }
        else { date = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day }
        store.saveFood(FoodEntry(id: existing?.id ?? UUID(), date: date, meal: meal,
                                 title: title.isEmpty ? (items.first?.name ?? "Mahlzeit") : title,
                                 items: items.filter { !$0.name.isEmpty || $0.macros.kcal > 0 },
                                 photo: existing?.photo, note: note, confidence: confidence))
        dismiss()
    }
}

/// Ein Lebensmittel bearbeiten (Name, Menge, Nährwerte).
private struct FoodItemEditor: View {
    @Binding var item: FoodItem
    let onDelete: () -> Void
    @State private var expanded = false
    /// Stand, von dem aus eine neue Menge die Nährwerte umrechnet.
    @State private var base: FoodItem?

    var body: some View {
        Card(spacing: 10) {
            Button { base = item; withAnimation(.snappy) { expanded.toggle() } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name.isEmpty ? "Neues Lebensmittel" : item.name).font(.app(16, .medium)).multilineTextAlignment(.leading)
                        Text((item.grams.map { "\(Int($0.rounded())) g · " } ?? "") + "\(Int(item.macros.kcal.rounded())) kcal")
                            .font(.app(14)).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.secondary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(RowButtonStyle())
            if expanded {
                TextField("Name", text: $item.name).font(.app(16)).padding(.horizontal, 14).frame(minHeight: 50).control()
                NumberField(label: "Menge", unit: "g", value: grams)
                NumberField(label: "Kalorien", unit: "kcal", value: number(\.kcal), decimals: false)
                NumberField(label: "Eiweiss", unit: "g", value: number(\.protein))
                NumberField(label: "Kohlenhydrate", unit: "g", value: number(\.carbs))
                NumberField(label: "Fett", unit: "g", value: number(\.fat))
                Text("Änderst du die Menge, rechnen sich die Nährwerte mit.").font(.app(14)).foregroundStyle(Theme.secondary)
                Button("Entfernen", action: onDelete).buttonStyle(SecondaryButtonStyle(tint: Theme.danger))
            }
        }
    }

    private var grams: Binding<Double?> {
        Binding(get: { item.grams }, set: { new in
            if let base, let old = base.grams, old > 0, let new, new > 0 {
                let f = new / old, m = base.macros
                item.macros = Macros(kcal: m.kcal * f, protein: m.protein * f, carbs: m.carbs * f, fat: m.fat * f)
            }
            item.grams = new
        })
    }

    private func number(_ path: WritableKeyPath<Macros, Double>) -> Binding<Double?> {
        Binding(get: { item.macros[keyPath: path] }, set: {
            item.macros[keyPath: path] = $0 ?? 0
            if item.grams ?? 0 > 0 { base = item }
        })
    }
}
