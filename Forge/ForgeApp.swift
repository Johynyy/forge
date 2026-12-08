import SwiftUI

@main
struct ForgeApp: App {
    @StateObject private var store: AppStore
    @StateObject private var health = HealthManager()
    private let sync: PhoneSync

    init() {
        let s = AppStore()
        _store = StateObject(wrappedValue: s)
        let sync = PhoneSync(store: s)
        self.sync = sync
        s.onChange = { [weak sync] in sync?.push() }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(health)
                .tint(.primary)
                .onAppear {
                    if DemoData.isEnabled { health.useDemoValues() } else { health.requestAccess() }
                    AppExpiry.scheduleReminder()
                    store.refreshReminders()
                    store.updateWidget()
                    sync.push()
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: AppStore
    /// Start-Tab per Startargument `-startTab N` (für automatische Screenshots).
    @State private var tab = UserDefaults.standard.integer(forKey: "startTab")
    /// Essen, das per forge://essen-Link geöffnet wurde.
    @State private var foodImport: FoodImport?
    @State private var badLink = false
    /// Bei Farbwechsel wird die ganze Oberfläche neu gezeichnet.
    @AppStorage(AccentChoice.storageKey) private var accentChoice = AccentChoice.limette.rawValue

    var body: some View {
        TabView(selection: $tab) {
            HomeView(selectTab: { tab = $0 })
                .tabItem { Label("Heute", systemImage: "flame.fill") }.tag(0)
            PlansView()
                .tabItem { Label("Training", systemImage: "dumbbell.fill") }.tag(1)
            NutritionView()
                .tabItem { Label("Ernährung", systemImage: "fork.knife") }.tag(2)
            StatsView()
                .tabItem { Label("Fortschritt", systemImage: "chart.line.uptrend.xyaxis") }.tag(3)
            ProfileView()
                .tabItem { Label("Profil", systemImage: "person.fill") }.tag(4)
        }
        .id(accentChoice)
        .onAppear {
            // Nur für automatische Screenshots: Link-Import ohne iOS-Abfrage testen.
            if DemoData.isEnabled, let link = UserDefaults.standard.string(forKey: "demoFoodLink"),
               let i = FoodImport.parse(text: link) { tab = 2; foodImport = i }
        }
        .onChange(of: store.settings) { _, _ in store.refreshReminders() }
        .onOpenURL { url in
            if url.host?.lowercased() == "heute" { tab = 0; return }
            if let i = FoodImport.parse(url: url) { tab = 2; foodImport = i } else { badLink = true }
        }
        .sheet(item: $foodImport) { i in
            AddFoodView(day: Date(), meal: i.meal ?? .forNow, imported: i)
        }
        .alert("Link nicht lesbar", isPresented: $badLink) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Der Link enthält kein Essen im FORGE-Format.")
        }
    }
}
