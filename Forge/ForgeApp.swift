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
                    health.requestAccess()
                    AppExpiry.scheduleReminder()
                    sync.push()
                }
        }
    }
}

struct RootView: View {
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            HomeView(selectTab: { tab = $0 })
                .tabItem { Label("Heute", systemImage: "flame.fill") }.tag(0)
            PlansView()
                .tabItem { Label("Training", systemImage: "dumbbell.fill") }.tag(1)
            StatsView()
                .tabItem { Label("Fortschritt", systemImage: "chart.line.uptrend.xyaxis") }.tag(2)
            ProfileView()
                .tabItem { Label("Profil", systemImage: "person.fill") }.tag(3)
        }
    }
}
