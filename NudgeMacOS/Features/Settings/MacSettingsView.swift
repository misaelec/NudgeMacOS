import SwiftUI
import SwiftData

struct MacSettingsView: View {
    @EnvironmentObject private var authService: MacAuthService
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<MacReminder> { !$0.isCompleted }) private var pendingReminders: [MacReminder]

    @State private var showSignOutConfirm = false
    @State private var showTagsSheet = false
    @AppStorage("dailySummaryEnabled") private var dailySummaryEnabled = false
    @AppStorage("displayName") private var displayName = ""
    @State private var editingDisplayName = false
    @State private var displayNameDraft = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Profile section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Profile")
                        .font(NudgeFont.headline())
                        .foregroundStyle(Color.nudgeSecondary)

                    VStack(spacing: 12) {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(Color.nudgePrimary.opacity(0.2))
                                    .frame(width: 52, height: 52)
                                Text(effectiveName.prefix(1).uppercased())
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(Color.nudgePrimary)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                if editingDisplayName {
                                    TextField("Display name", text: $displayNameDraft)
                                        .textFieldStyle(.roundedBorder)
                                        .frame(width: 200)
                                        .onSubmit {
                                            displayName = displayNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                                            editingDisplayName = false
                                        }
                                } else {
                                    Text(effectiveName)
                                        .font(NudgeFont.headline())
                                        .foregroundStyle(.white)
                                }
                                Text(authService.currentUserEmail ?? "")
                                    .font(NudgeFont.callout())
                                    .foregroundStyle(Color.nudgeTertiary)
                            }
                            Spacer()

                            Button {
                                if editingDisplayName {
                                    displayName = displayNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                                    editingDisplayName = false
                                } else {
                                    displayNameDraft = displayName.isEmpty ? (authService.currentUserName ?? "") : displayName
                                    editingDisplayName = true
                                }
                            } label: {
                                Text(editingDisplayName ? "Save" : "Edit")
                                    .font(NudgeFont.callout())
                                    .foregroundStyle(Color.nudgePrimary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(16)
                        .nudgeCard()
                    }
                }

                // Notifications section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Notifications")
                        .font(NudgeFont.headline())
                        .foregroundStyle(Color.nudgeSecondary)

                    VStack(spacing: 1) {
                        HStack(spacing: 12) {
                            Image(systemName: "sun.max")
                                .font(.system(size: 15))
                                .foregroundStyle(.yellow)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Daily Morning Summary")
                                    .font(NudgeFont.body())
                                    .foregroundStyle(.white)
                                Text("Receive a summary of pending reminders at 8:00 AM")
                                    .font(NudgeFont.caption())
                                    .foregroundStyle(Color.nudgeTertiary)
                            }
                            Spacer()
                            Toggle("", isOn: $dailySummaryEnabled)
                                .labelsHidden()
                                .onChange(of: dailySummaryEnabled) { _, enabled in
                                    if enabled {
                                        MacNotificationService.shared.scheduleDailySummary(pendingCount: pendingReminders.count)
                                    } else {
                                        MacNotificationService.shared.cancelDailySummary()
                                    }
                                }
                        }
                        .padding(14)
                        .nudgeCard()
                    }
                }

                // Tags section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Organization")
                        .font(NudgeFont.headline())
                        .foregroundStyle(Color.nudgeSecondary)

                    Button {
                        showTagsSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "tag")
                                .font(.system(size: 15))
                                .foregroundStyle(Color.nudgePrimary)
                                .frame(width: 24)
                            Text("Manage Tags")
                                .font(NudgeFont.body())
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12))
                                .foregroundStyle(Color.nudgeTertiary)
                        }
                        .padding(14)
                        .nudgeCard()
                    }
                    .buttonStyle(.plain)
                }

                // Sync section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Data")
                        .font(NudgeFont.headline())
                        .foregroundStyle(Color.nudgeSecondary)

                    SettingsRow(icon: "arrow.clockwise", title: "Sync Now", iconColor: Color.nudgePrimary) {
                        Task {
                            await MacSupabaseSyncService.shared.fetchAll(context: modelContext)
                        }
                    }
                }

                // App info
                VStack(alignment: .leading, spacing: 16) {
                    Text("About")
                        .font(NudgeFont.headline())
                        .foregroundStyle(Color.nudgeSecondary)

                    VStack(spacing: 1) {
                        InfoRow(label: "Version", value: "1.0.0")
                        InfoRow(label: "Platform", value: "macOS")
                        InfoRow(label: "Backend", value: "nudgereminds.com")
                    }
                    .nudgeCard()
                }

                // Sign out
                VStack(alignment: .leading, spacing: 16) {
                    Text("Session")
                        .font(NudgeFont.headline())
                        .foregroundStyle(Color.nudgeSecondary)

                    Button {
                        showSignOutConfirm = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .foregroundStyle(.red)
                            Text("Sign Out")
                                .foregroundStyle(.red)
                        }
                        .font(NudgeFont.body())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .nudgeCard()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(24)
        }
        .background(Color.nudgeBackground)
        .navigationTitle("Settings")
        .confirmationDialog("Sign Out", isPresented: $showSignOutConfirm, titleVisibility: .visible) {
            Button("Sign Out", role: .destructive) {
                authService.signOut()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your local data will be preserved.")
        }
        .sheet(isPresented: $showTagsSheet) {
            MacTagsView()
        }
    }

    private var effectiveName: String {
        if !displayName.isEmpty { return displayName }
        return authService.currentUserName ?? "Nudge User"
    }
}

struct SettingsRow: View {
    let icon: String
    let title: String
    let iconColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundStyle(iconColor)
                    .frame(width: 24)
                Text(title)
                    .font(NudgeFont.body())
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.nudgeTertiary)
            }
            .padding(14)
            .nudgeCard()
        }
        .buttonStyle(.plain)
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(NudgeFont.body())
                .foregroundStyle(Color.nudgeSecondary)
            Spacer()
            Text(value)
                .font(NudgeFont.body())
                .foregroundStyle(Color.nudgeTertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
