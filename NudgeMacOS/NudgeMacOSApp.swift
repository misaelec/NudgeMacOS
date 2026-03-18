import SwiftUI
import SwiftData

@main
struct NudgeMacOSApp: App {
    @StateObject private var authService = MacAuthService.shared

    init() {
        Task {
            await MacAlarmService.shared.requestAuthorization()
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .modelContainer(for: [
                    MacReminder.self,
                    MacEvent.self,
                    MacJournalEntry.self,
                    MacTag.self,
                    MacFocusSession.self,
                ])
                .environmentObject(authService)
                .frame(minWidth: 900, minHeight: 600)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
