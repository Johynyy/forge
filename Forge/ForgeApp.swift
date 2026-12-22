import SwiftUI

@main
struct ForgeApp: App {
    @StateObject private var store: AppStore
    @StateObject private var health = HealthManager()
    @StateObject private var nav = Navigator()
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
                .environmentObject(nav)
                .environment(\.locale, Fmt.locale)
                .tint(Theme.accentText)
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
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var nav: Navigator
    @Environment(\.scenePhase) private var scenePhase
    /// Essen, das per forge://essen-Link geöffnet wurde.
    @State private var foodImport: FoodImport?
    @State private var badLink = false

    var body: some View {
        TabView(selection: $nav.tab) {
            HomeView().tabItem { Label("Heute", systemImage: "house.fill") }.tag(Navigator.Tab.home)
            PlansView().tabItem { Label("Training", systemImage: "dumbbell.fill") }.tag(Navigator.Tab.training)
            NutritionView().tabItem { Label("Ernährung", systemImage: "fork.knife") }.tag(Navigator.Tab.food)
            StatsView().tabItem { Label("Fortschritt", systemImage: "chart.line.uptrend.xyaxis") }.tag(Navigator.Tab.progress)
            ProfileView().tabItem { Label("Profil", systemImage: "person.fill") }.tag(Navigator.Tab.profile)
        }
        .fullScreenCover(item: $nav.session) { WorkoutView(session: $0) }
        .confirmationDialog("Du hast noch ein angefangenes Training", isPresented: Binding(
            get: { nav.waitingPlan != nil }, set: { if !$0 { nav.waitingPlan = nil } }), titleVisibility: .visible,
            presenting: nav.waitingPlan) { plan in
            Button("\(store.activeWorkout?.planName ?? "Training") weitermachen") { nav.resume(store: store) }
            Button("Speichern und \(plan.name) starten") {
                _ = store.saveUnfinishedWorkout()
                nav.start(plan, store: store)
            }
            Button("Verwerfen und \(plan.name) starten", role: .destructive) {
                store.keepActiveWorkout(nil)
                nav.start(plan, store: store)
            }
        }
        .onAppear {
            if DemoData.isEnabled { DemoData.open(nav, store) }
            // Nur für automatische Screenshots: Link-Import ohne iOS-Abfrage testen.
            if DemoData.isEnabled, let link = UserDefaults.standard.string(forKey: "demoFoodLink"),
               let i = FoodImport.parse(text: link) { nav.tab = .food; foodImport = i }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.load() } else { store.flush() }
        }
        .onChange(of: store.settings) { _, _ in store.refreshReminders() }
        .onOpenURL { url in
            if url.host?.lowercased() == "heute" { nav.tab = .home; return }
            if let i = FoodImport.parse(url: url) { nav.tab = .food; foodImport = i } else { badLink = true }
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
