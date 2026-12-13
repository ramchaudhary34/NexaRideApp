//
//  SplashView.swift
//  NexaRideApp
//

import SwiftUI

/// Lightweight branded launch screen shown while the session is restored.
struct SplashView: View {
    @State private var isVisible = false

    var body: some View {
        VStack(spacing: 20) {
            NexaLogo(size: 88, isAnimating: false)
                .scaleEffect(isVisible ? 1 : 0.8)
                .opacity(isVisible ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: isVisible)

            VStack(spacing: 6) {
                Text("NexaRide")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(NexaColor.secondary)
                Text("Rent smarter across Nepal")
                    .font(.subheadline)
                    .foregroundStyle(NexaColor.textSecondary)
            }
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 8)
            .animation(.easeOut(duration: 0.5).delay(0.2), value: isVisible)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .screenBackground()
        .onAppear { isVisible = true }
    }
}

#Preview {
    SplashView()
}
