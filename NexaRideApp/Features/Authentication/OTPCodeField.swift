//
//  OTPCodeField.swift
//  NexaRideApp
//

import SwiftUI

/// Six animated digit boxes backed by a single hidden text field (supports SMS autofill).
struct OTPCodeField: View {
    @Binding var code: String
    var length = 6
    var hasError = false
    var isFocused: FocusState<Bool>.Binding

    @State private var caretVisible = true

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused(isFocused)
                .opacity(0.02)
                .accessibilityLabel("Verification code")

            HStack(spacing: 10) {
                ForEach(0..<length, id: \.self) { index in
                    digitBox(at: index)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused.wrappedValue = true }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(530))
                caretVisible.toggle()
            }
        }
    }

    private func digitBox(at index: Int) -> some View {
        let characters = Array(code)
        let digit = index < characters.count ? String(characters[index]) : nil
        let isActive = isFocused.wrappedValue && index == min(characters.count, length - 1) && characters.count < length
        let borderColor: Color = hasError ? NexaColor.error : (isActive || digit != nil ? NexaColor.primary : NexaColor.textSecondary.opacity(0.25))

        return ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(NexaColor.surface)
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(borderColor, lineWidth: isActive ? 2 : 1.2)

            if let digit {
                Text(digit)
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(NexaColor.secondary)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            } else if isActive {
                Capsule()
                    .fill(NexaColor.primary)
                    .frame(width: 2, height: 24)
                    .opacity(caretVisible ? 1 : 0)
                    .animation(.easeInOut(duration: 0.25), value: caretVisible)
            }
        }
        .frame(height: 56)
        .shadow(color: isActive ? NexaColor.primary.opacity(0.3) : .clear, radius: 8, y: 3)
        .scaleEffect(isActive ? 1.06 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: digit)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isActive)
    }
}
