import AuthenticationServices
import SwiftUI

struct AuthView: View {
    let auth: AuthService

    @State private var email = ""
    @State private var isSendingOTP = false

    var body: some View {
        ZStack {
            ClockdTheme.obsidian.ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                VStack(spacing: 10) {
                    Circle()
                        .fill(ClockdTheme.amber)
                        .frame(width: 10, height: 10)

                    Text("CLOCKD")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .tracking(6)
                        .foregroundStyle(ClockdTheme.textPrimary)

                    Text("Photo check-ins, lift logs, and weekly streaks with your crew.")
                        .font(.subheadline)
                        .foregroundStyle(ClockdTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                VStack(spacing: 14) {
                    SignInWithAppleButton(.signIn) { request in
                        auth.prepareAppleRequest(request)
                    } onCompletion: { result in
                        Task {
                            await auth.handleAppleAuthorization(result)
                        }
                    }
                    .signInWithAppleButtonStyle(.white)
                    .frame(height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    HStack {
                        Rectangle().fill(ClockdTheme.hairline).frame(height: 1)
                        Text("OR")
                            .font(.caption2.monospaced())
                            .foregroundStyle(ClockdTheme.textSecondary)
                        Rectangle().fill(ClockdTheme.hairline).frame(height: 1)
                    }
                    .padding(.vertical, 4)

                    VStack(spacing: 10) {
                        TextField("you@example.com", text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(14)
                            .background(ClockdTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(ClockdTheme.hairline, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(ClockdTheme.textPrimary)

                        Button {
                            Task {
                                isSendingOTP = true
                                await auth.sendMagicLink(email: email)
                                isSendingOTP = false
                            }
                        } label: {
                            HStack {
                                if isSendingOTP {
                                    ProgressView().tint(ClockdTheme.obsidian)
                                } else {
                                    Text("Continue with Magic Link")
                                        .fontWeight(.semibold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(ClockdTheme.amber)
                            .foregroundStyle(ClockdTheme.obsidian)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .disabled(isSendingOTP)
                    }
                }
                .padding(.horizontal, 24)

                if let sentTo = auth.magicLinkSentTo {
                    Text("Magic link sent to \(sentTo). Open it on this device to finish signing in.")
                        .font(.footnote)
                        .foregroundStyle(ClockdTheme.amber)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                if let error = auth.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(ClockdTheme.danger)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                Spacer()
            }
        }
    }
}
