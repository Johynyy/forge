import SwiftUI

@main
struct ForgeApp: App {
    @StateObject private var store: AppStore
    @StateObject private var health = HealthManager()
    @StateObject private var nav = Navigator()
    @StateObject private var inbox = FoodInbox()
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
                .environmentObject(inbox)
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
    @EnvironmentObject private var inbox: FoodInbox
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
            inbox.collect(into: store)
            if DemoData.isEnabled { DemoData.open(nav, store) }
            #if targetEnvironment(simulator)
            DemoScroll.start()
            #endif
            // Nur für automatische Screenshots: Link-Import ohne iOS-Abfrage testen.
            if DemoData.isEnabled, let link = UserDefaults.standard.string(forKey: "demoFoodLink"),
               let i = FoodImport.parse(text: link) { nav.tab = .food; foodImport = i }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.load(); inbox.collect(into: store) } else { store.flush() }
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

#if targetEnvironment(simulator)
/// Nur für automatische Screenshots: scrollt den vordersten Bildschirm wie mit dem Finger (`-demoScroll 700`).
private enum DemoScroll {
    static func start() {
        guard DemoData.scrolled > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            var top = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
            while let next = top?.presentedViewController { top = next }
            guard let view = top?.view else { return }
            let lists = scrollViews(in: view).filter { $0.contentSize.height > $0.bounds.height && $0.bounds.height > 300 }
            // Von hinten suchen: Bei geöffneten Unterseiten liegt die sichtbare Liste zuletzt.
            guard let list = lists.reversed().max(by: { $0.bounds.height < $1.bounds.height }) else { return }
            let lowest = list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height
            list.setContentOffset(CGPoint(x: 0, y: min(DemoData.scrolled - list.adjustedContentInset.top, lowest)), animated: false)
        }
    }

    private static func scrollViews(in view: UIView) -> [UIScrollView] {
        guard !view.isHidden, view.alpha > 0 else { return [] }
        return (view as? UIScrollView).map { [$0] } ?? view.subviews.flatMap { scrollViews(in: $0) }
    }
}
#endif
