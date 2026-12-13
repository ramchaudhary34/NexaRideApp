//
//  AuthTextField.swift
//  NexaRideApp
//

import SwiftUI

/// Text field with a leading icon, floating label, animated focus glow, and inline error.
/// Set `isSecure` for password entry; a visibility toggle is shown automatically.
struct AuthTextField<Field: Hashable>: View {
    let title: LocalizedStringKey
    let systemImage: String
    @Binding var text: String
    let field: Field
    var focus: FocusState<Field?>.Binding
    var error: String?
    var isSecure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var autocapitalization: TextInputAutocapitalization = .never
    var submitLabel: SubmitLabel = .next
    var onSubmit: () -> Void = {}

    @State private var isRevealed = false

    private var isFocused: Bool { focus.wrappedValue == field }
    private var isFloating: Bool { isFocused || !text.isEmpty }
    private var hasError: Bool { error != nil }

    private var accent: Color {
        hasError ? NexaColor.error : (isFocused ? NexaColor.primary : NexaColor.textSecondary)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 22)
                    .symbolEffect(.bounce, value: isFocused)
                    .accessibilityHidden(true)

                ZStack(alignment: .leading) {
                    Text(title)
                        .font(isFloating ? .caption.weight(.semibold) : .body)
                        .foregroundStyle(isFloating ? accent : NexaColor.textSecondary)
                        .offset(y: isFloating ? -13 : 0)
                        .accessibilityHidden(true)

                    input
                        .font(.body)
                        .foregroundStyle(NexaColor.secondary)
                        .offset(y: isFloating ? 8 : 0)
                        .focused(focus, equals: field)
                        .submitLabel(submitLabel)
                        .onSubmit(onSubmit)
                        .accessibilityLabel(Text(title))
                }
                .frame(minHeight: 58)

                if isSecure {
                    Button {
                        isRevealed.toggle()
                        focus.wrappedValue = field
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash.fill" : "eye.fill")
                            .contentTransition(.symbolEffect(.replace))
                            .foregroundStyle(NexaColor.textSecondary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(isRevealed ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, 16)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(NexaColor.surface.opacity(isFocused ? 0.95 : 0.75))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(accent.opacity(isFocused || hasError ? 1 : 0.18), lineWidth: isFocused ? 2 : 1)
            }
            .shadow(color: isFocused ? accent.opacity(0.35) : .clear, radius: 12, y: 4)
            .scaleEffect(isFocused ? 1.015 : 1)
            .contentShape(Rectangle())
            .onTapGesture { focus.wrappedValue = field }

            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(NexaColor.error)
                    .padding(.leading, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isFocused)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isFloating)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: error)
    }

    @ViewBuilder
    private var input: some View {
        if isSecure && !isRevealed {
            SecureField("", text: $text)
                .textContentType(contentType)
        } else {
            TextField("", text: $text)
                .keyboardType(keyboard)
                .textContentType(contentType)
                .textInputAutocapitalization(autocapitalization)
                .autocorrectionDisabled()
        }
    }
}
