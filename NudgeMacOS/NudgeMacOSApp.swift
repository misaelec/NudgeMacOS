import SwiftUI
import SwiftData
import AppKit

// MARK: - App Delegate

class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?

    override init() {
        super.init()
        AppDelegate.shared = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Update dock badge with pending reminders on launch
        // This will be updated by MacRemindersView once data is loaded
        updateDockBadge(count: 0)
    }

    func updateDockBadge(count: Int) {
        if count > 0 {
            NSApp.dockTile.badgeLabel = "\(count)"
        } else {
            NSApp.dockTile.badgeLabel = nil
        }
    }
}

// MARK: - Main App

@main
struct NudgeMacOSApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var authService = MacAuthService.shared

    init() {
        Task {
            await MacAlarmService.shared.requestAuthorization()
            await MacNotificationService.shared.requestAuthorization()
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
                    MacObjective.self,
                    MacKeyResult.self,
                    MacFearObjective.self,
                    MacFearActionStep.self,
                ])
                .environmentObject(authService)
                .frame(minWidth: 900, minHeight: 600)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Actions") {
                Button("Quick Add Reminder") {
                    NotificationCenter.default.post(name: .nudgeQuickAdd, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }
        }

        MenuBarExtra("Nudge", systemImage: "sparkles") {
            MenuBarView()
                .modelContainer(for: [
                    MacReminder.self,
                    MacEvent.self,
                    MacJournalEntry.self,
                    MacTag.self,
                    MacFocusSession.self,
                    MacObjective.self,
                    MacKeyResult.self,
                    MacFearObjective.self,
                    MacFearActionStep.self,
                ])
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Notification Name

extension Notification.Name {
    static let nudgeQuickAdd = Notification.Name("nudgeQuickAdd")
}
