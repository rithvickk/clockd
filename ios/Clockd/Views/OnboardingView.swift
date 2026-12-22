import SwiftUI

struct OnboardingView: View {
    let auth: AuthService

    @State private var username = ""
    @State private var displayName = ""
    @State private var isSaving = false

    private var normalizedUsername: String {
        username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var isValid: Bool {
        AuthService.isValidUsername(normalizedUsername)
    }

    var body: some View {
        ZStack {
            ClockdTheme.obsidian.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 20) {
                Spacer()

                Text("Choose your handle")
                    .font(.largeTitle.bold())
                    .foregroundStyle(ClockdTheme.textPrimary)

                Text("Friends and crews find you by username. Use 3–20 lowercase letters, numbers, underscores, or periods.")
                    .font(.subheadline)
                    .foregroundStyle(ClockdTheme.textSecondary)

                VStack(spacing: 12) {
                    TextField("username", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(14)
                        .background(ClockdTheme.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isValid || username.isEmpty ? ClockdTheme.hairline : ClockdTheme.danger, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(ClockdTheme.textPrimary)

                    TextField("Display name (optional)", text: $displayName)
                        .padding(14)
                        .background(ClockdTheme.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(ClockdTheme.hairline, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(ClockdTheme.textPrimary)
                }

                if let error = auth.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(ClockdTheme.danger)
                }

                Button {
                    Task {
                        isSaving = true
                        _ = await auth.saveOnboardingUsername(
                            normalizedUsername,
                            displayName: displayName
                        )
                        isSaving = false
                    }
                } label: {
                    HStack {
                        if isSaving {
                            ProgressView().tint(ClockdTheme.obsidian)
                        } else {
                            Text("Continue")
                                .fontWeight(.semibold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(isValid ? ClockdTheme.amber : ClockdTheme.surface)
                    .foregroundStyle(isValid ? ClockdTheme.obsidian : ClockdTheme.textSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(!isValid || isSaving)

                Spacer()
            }
            .padding(24)
        }
        .onAppear {
            if let existingName = auth.profile?.displayName, displayName.isEmpty {
                displayName = existingName
            }
        }
    }
}

private extension Color {
    static let zincMuted = Color(white: 0.35)
}
