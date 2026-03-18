import SwiftUI
import SwiftData

enum NavSection: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard"
    case reminders = "Reminders"
    case calendar = "Calendar"
    case focus = "Focus"
    case journal = "Journal"
    case objectives = "Objectives"
    case fears = "Fear-Setting"
    case statistics = "Statistics"
    case chat = "AI Chat"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .reminders: return "checklist"
        case .calendar: return "calendar"
        case .focus: return "timer"
        case .journal: return "book.pages"
        case .objectives: return "target"
        case .fears: return "shield.lefthalf.filled"
        case .statistics: return "chart.bar"
        case .chat: return "sparkles"
        case .settings: return "gearshape"
        }
    }
}

struct AppRootView: View {
    @EnvironmentObject private var authService: MacAuthService
    @Environment(\.modelContext) private var modelContext
    @State private var selectedSection: NavSection? = .dashboard

    var body: some View {
        Group {
            if authService.isAuthenticated {
                mainContent
            } else {
                SignInView()
            }
        }
        .onChange(of: authService.isAuthenticated) { _, isAuthenticated in
            if isAuthenticated {
                Task {
                    await MacSupabaseSyncService.shared.fetchAll(context: modelContext)
                }
            }
        }
    }

    private var mainContent: some View {
        NavigationSplitView {
            sidebarContent
        } detail: {
            detailContent
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var sidebarContent: some View {
        List(NavSection.allCases, selection: $selectedSection) { section in
            Label(section.rawValue, systemImage: section.icon)
                .tag(section)
        }
        .navigationTitle("Nudge")
        .listStyle(.sidebar)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    Task {
                        await MacSupabaseSyncService.shared.fetchAll(context: modelContext)
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Sync")
            }
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch selectedSection ?? .dashboard {
        case .dashboard: DashboardView()
        case .reminders: MacRemindersView()
        case .calendar: MacCalendarView()
        case .focus: MacFocusView()
        case .journal: MacJournalView()
        case .objectives: MacObjectivesView()
        case .fears: MacFearView()
        case .statistics: MacStatisticsView()
        case .chat: MacChatView()
        case .settings: MacSettingsView()
        }
    }
}
