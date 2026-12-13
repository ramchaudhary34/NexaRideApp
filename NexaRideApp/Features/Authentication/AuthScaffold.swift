//
//  AuthScaffold.swift
//  NexaRideApp
//

import SwiftUI

/// Shared layout for auth screens: brand header and a clean form card.
struct AuthScaffold<Content: View>: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    var showsLogo = true
    @ViewBuilder let content: Content

    @State private var hasAppeared = false

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 20) {
                    if showsLogo {
                        NexaLogo(size: 56)
                            .padding(.top, 12)
                    }

                    VStack(spacing: 8) {
                        Text(title)
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(NexaColor.secondary)
                        Text(subtitle)
                            .font(.body)
                            .foregroundStyle(NexaColor.textSecondary)
                    }
                    .multilineTextAlignment(.center)
                }
                .staggeredAppear(hasAppeared, index: 0)

                VStack(spacing: 18) {
                    content
                }
                .cardStyle(padding: 24, cornerRadius: 28)
                .staggeredAppear(hasAppeared, index: 1, distance: 40)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollBounceBehavior(.basedOnSize)
        .screenBackground()
        .onAppear { hasAppeared = true }
    }
}
