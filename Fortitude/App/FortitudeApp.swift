import SwiftUI
import SwiftData

@main
struct FortitudeApp: App {
    @State private var library = ExerciseLibrary()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(library)
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: [WorkoutSession.self, SetEntry.self, WeightEntry.self, ExercisePhoto.self])
    }
}

struct RootView: View {
    @AppStorage(AccentStyle.storageKey) private var accent = AccentStyle.ink.rawValue

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max") }
            LibraryView()
                .tabItem { Label("Library", systemImage: "books.vertical") }
            StatsView()
                .tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }
            CoachView()
                .tabItem { Label("Coach", systemImage: "cross.case") }
        }
        .tint(Theme.accent)
        .id(accent)   // redraw everything when the colour changes
    }
}
