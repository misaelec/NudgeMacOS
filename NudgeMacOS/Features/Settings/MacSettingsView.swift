import SwiftUI
import SwiftData

struct MacSettingsView: View {
    @EnvironmentObject private var authService: MacAuthService
    @Environment(\.modelContext) private var modelContext
    @State private var showSignOutConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Profile section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Account")
                        .font(NudgeFont.headline())
                        .foregroundStyle(Color.nudgeSecondary)

                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.nudgePrimary.opacity(0.2))
                                .frame(width: 52, height: 52)
                            Text(authService.currentUserName?.prefix(1).uppercased() ?? "N")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(Color.nudgePrimary)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(authService.currentUserName ?? "Nudge User")
                                .font(NudgeFont.headline())
                                .foregroundStyle(.white)
                            Text(authService.currentUserEmail ?? "")
                                .font(NudgeFont.callout())
                                .foregroundStyle(Color.nudgeTertiary)
                        }
                        Spacer()
                    }
                    .padding(16)
                    .nudgeCard()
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
