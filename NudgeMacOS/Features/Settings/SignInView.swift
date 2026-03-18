import SwiftUI

struct SignInView: View {
    @EnvironmentObject private var authService: MacAuthService

    @State private var email = ""
    @State private var password = ""
    @State private var isSigningIn = false
    @State private var errorMessage: String?
    @State private var showEmailForm = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 32) {
                // Logo
                VStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.nudgePrimary.opacity(0.15))
                            .frame(width: 80, height: 80)
                        Image(systemName: "sparkles")
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(Color.nudgePrimary)
                    }
                    VStack(spacing: 6) {
                        Text("Nudge")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)
                        Text("Your AI productivity companion")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeSecondary)
                    }
                }

                if showEmailForm {
                    emailSignInForm
                } else {
                    mainSignInButtons
                }

                if let error = errorMessage {
                    Text(error)
                        .font(NudgeFont.callout())
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: 360)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.nudgeBackground)
    }

    private var mainSignInButtons: some View {
        VStack(spacing: 12) {
            Button {
                Task { await authService.signInWithGoogle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "globe")
                    Text("Continue with Google")
                        .font(NudgeFont.headline())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.nudgePrimary)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)

            Button {
                showEmailForm = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "envelope")
                    Text("Continue with Email")
                        .font(NudgeFont.headline())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.nudgeSurface)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.nudgeBorder, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var emailSignInForm: some View {
        VStack(spacing: 16) {
            VStack(spacing: 10) {
                TextField("Email", text: $email)
                    .textFieldStyle(.roundedBorder)
                    .textContentType(.emailAddress)

                SecureField("Password", text: $password)
                    .textFieldStyle(.roundedBorder)
                    .textContentType(.password)
                    .onSubmit { signInWithEmail() }
            }

            HStack(spacing: 10) {
                Button("Back") {
                    showEmailForm = false
                    errorMessage = nil
                }
                .foregroundStyle(Color.nudgeSecondary)

                Spacer()

                Button {
                    signInWithEmail()
                } label: {
                    HStack {
                        if isSigningIn {
                            ProgressView()
                                .scaleEffect(0.7)
                                .tint(.white)
                        }
                        Text("Sign In")
                            .font(NudgeFont.headline())
                    }
                    .frame(width: 100)
                    .padding(.vertical, 8)
                    .background(email.isEmpty || password.isEmpty ? Color.nudgeSurface : Color.nudgePrimary)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .disabled(email.isEmpty || password.isEmpty || isSigningIn)
            }
        }
    }

    private func signInWithEmail() {
        guard !email.isEmpty, !password.isEmpty else { return }
        isSigningIn = true
        errorMessage = nil
        Task {
            do {
                try await authService.signInWithEmail(email, password: password)
            } catch {
                errorMessage = error.localizedDescription
            }
            isSigningIn = false
        }
    }
}
