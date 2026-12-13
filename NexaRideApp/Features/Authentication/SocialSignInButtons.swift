//
//  SocialSignInButtons.swift
//  NexaRideApp
//

import AuthenticationServices
import SwiftUI

/// Apple and Google sign-in buttons shared by the login and registration screens.
struct SocialSignInButtons: View {
    let isDisabled: Bool
    let onAppleRequest: (ASAuthorizationAppleIDRequest) -> Void
    let onAppleCompletion: (Result<ASAuthorization, Error>) -> Void
    let onGoogle: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 12) {
            // Apple's own button keeps us aligned with the Human Interface Guidelines.
            SignInWithAppleButton(.continue, onRequest: onAppleRequest, onCompletion: onAppleCompletion)
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            Button(action: onGoogle) {
                HStack(spacing: 10) {
                    Text("G")
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(Color(hex: 0x4285F4))
                    Text("Continue with Google")
                        .font(.headline)
                        .foregroundStyle(NexaColor.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 54)
                .background {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(NexaColor.surface)
                        .strokeBorder(NexaColor.border, lineWidth: 1)
                }
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(PressableButtonStyle())
        }
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.6 : 1)
    }
}
