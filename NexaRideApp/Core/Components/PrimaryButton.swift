//
//  PrimaryButton.swift
//  NexaRideApp
//

import SwiftUI

/// Solid brand call-to-action. Shows a spinner in place of the label while loading.
struct PrimaryButton: View {
    let title: LocalizedStringKey
    var systemImage: String?
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                        .transition(.opacity)
                } else {
                    HStack(spacing: 8) {
                        Text(title)
                        if let systemImage {
                            Image(systemName: systemImage)
                                .font(.body.weight(.semibold))
                        }
                    }
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(NexaColor.primary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(isLoading ? 0.85 : 1)
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(isLoading)
        .animation(.easeInOut(duration: 0.2), value: isLoading)
        .accessibilityLabel(isLoading ? Text("Loading") : Text(title))
    }
}

#Preview {
    VStack(spacing: 20) {
        PrimaryButton(title: "Sign In", systemImage: "arrow.right") {}
        PrimaryButton(title: "Sign In", isLoading: true) {}
    }
    .padding()
}
