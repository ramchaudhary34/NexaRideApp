//
//  ProfileView.swift
//  NexaRideApp
//

import SwiftUI

struct ProfileView: View {
    let dependencies: AppDependencies
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.navigate) private var navigate
    @State private var isConfirmingLogout = false
    @State private var isLoggingOut = false
    @State private var hasAppeared = false

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let user = coordinator.currentUser {
                    header(user).staggeredAppear(hasAppeared, index: 0)
                    roleCard(user).staggeredAppear(hasAppeared, index: 1)
                }

                menuSection("Account", index: 2) {
                    row("Edit profile", symbol: "person.text.rectangle.fill", color: NexaColor.primary) { navigate(.editProfile) }
                    row("Change password", symbol: "key.fill", color: NexaColor.indigo) { navigate(.changePassword) }
                    row("Payment history", symbol: "creditcard.fill", color: NexaColor.success) { navigate(.paymentHistory) }
                }

                menuSection("Preferences", index: 3) {
                    row("Notifications", symbol: "bell.badge.fill", color: NexaColor.warning) { navigate(.notificationSettings) }
                }

                menuSection("Help", index: 4) {
                    row("Help & support", symbol: "questionmark.bubble.fill", color: NexaColor.cyan) { navigate(.support) }
                    linkRow("Privacy policy", symbol: "hand.raised.fill", url: "https://nexaride.example.com/privacy")
                    linkRow("Terms & conditions", symbol: "doc.text.fill", url: "https://nexaride.example.com/terms")
                }

                menuSection("", index: 5) {
                    row("Log out", symbol: "rectangle.portrait.and.arrow.right", color: NexaColor.error, showsChevron: false) {
                        isConfirmingLogout = true
                    }
                    row("Delete account", symbol: "trash.fill", color: NexaColor.error) { navigate(.deleteAccount) }
                }

                Text("NexaRide \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                    .font(.caption)
                    .foregroundStyle(NexaColor.textSecondary)
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle("Profile")
        .disabled(isLoggingOut)
        .confirmationDialog("Log out of NexaRide?", isPresented: $isConfirmingLogout, titleVisibility: .visible) {
            Button("Log Out", role: .destructive) {
                isLoggingOut = true
                Task { await coordinator.logout() }
            }
        }
        .onAppear { hasAppeared = true }
    }

    private func header(_ user: User) -> some View {
        VStack(spacing: 12) {
            AvatarView(name: user.fullName, url: user.avatarURL, size: 88)
                .overlay(alignment: .bottomTrailing) {
                    if user.isVerified {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title3)
                            .foregroundStyle(.white, NexaColor.primary)
                            .background(Circle().fill(.white).padding(2))
                            .accessibilityLabel("Verified")
                    }
                }
            Text(user.fullName)
                .font(.title2.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
            VStack(spacing: 4) {
                Label(user.email, systemImage: "envelope.fill")
                if let phone = user.phone {
                    Label(phone, systemImage: "phone.fill")
                }
            }
            .font(.subheadline)
            .foregroundStyle(NexaColor.textSecondary)

            HStack(spacing: 8) {
                StatusBadge(
                    title: coordinator.activeRole == .provider ? "Provider" : "Customer",
                    tone: .info,
                    symbol: coordinator.activeRole == .provider ? "briefcase.fill" : "person.fill"
                )
                StatusBadge(
                    title: user.isVerified ? "Verified" : "Unverified",
                    tone: user.isVerified ? .success : .warning,
                    symbol: user.isVerified ? "checkmark.shield.fill" : "exclamationmark.shield.fill"
                )
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle(padding: 24, cornerRadius: 28)
    }

    @ViewBuilder
    private func roleCard(_ user: User) -> some View {
        let isProvider = user.roles.contains(.provider)
        let inProviderMode = coordinator.activeRole == .provider
        Button {
            if isProvider {
                withAnimation(.smooth(duration: 0.6)) {
                    coordinator.switchRole(to: inProviderMode ? .customer : .provider)
                }
            } else {
                navigate(.providerRegistration)
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: isProvider ? "arrow.left.arrow.right" : "briefcase.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(NexaColor.primary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .symbolEffect(.rotate, value: inProviderMode)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isProvider ? (inProviderMode ? "Switch to Customer mode" : "Switch to Provider mode") : "Become a provider")
                        .font(.headline)
                        .foregroundStyle(NexaColor.secondary)
                    Text(isProvider ? "Change how you use NexaRide" : "List your vehicles and start earning")
                        .font(.caption)
                        .foregroundStyle(NexaColor.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(NexaColor.primary)
            }
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(NexaColor.primarySoft)
                    .strokeBorder(NexaColor.primary.opacity(0.15), lineWidth: 1)
            }
        }
        .buttonStyle(PressableButtonStyle())
        .sensoryFeedback(.impact, trigger: inProviderMode)
    }

    private func menuSection<Content: View>(_ title: LocalizedStringKey, index: Int, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(NexaColor.textSecondary)
                .textCase(.uppercase)
                .padding(.leading, 8)
            VStack(spacing: 0) {
                content()
            }
            .cardStyle(padding: 6, cornerRadius: 22)
        }
        .staggeredAppear(hasAppeared, index: index)
    }

    private func row(_ title: LocalizedStringKey, symbol: String, color: Color, showsChevron: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowLabel(title, symbol: symbol, color: color, trailing: showsChevron ? "chevron.right" : nil)
        }
        .buttonStyle(.plain)
    }

    private func linkRow(_ title: LocalizedStringKey, symbol: String, url: String) -> some View {
        Link(destination: URL(string: url) ?? URL(filePath: "/")) {
            rowLabel(title, symbol: symbol, color: NexaColor.textSecondary, trailing: "arrow.up.right")
        }
    }

    private func rowLabel(_ title: LocalizedStringKey, symbol: String, color: Color, trailing: String?) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(color, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(color == NexaColor.error ? NexaColor.error : NexaColor.secondary)
            Spacer()
            if let trailing {
                Image(systemName: trailing)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(NexaColor.textSecondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

// MARK: - Edit profile

struct EditProfileView: View {
    private enum Field: Hashable { case name, phone }

    private let repository: ProfileRepository
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?
    @State private var fullName = ""
    @State private var phone = ""
    @State private var errors: [Field: String] = [:]
    @State private var submission = AuthSubmission()

    init(dependencies: AppDependencies) {
        repository = dependencies.profile
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                AvatarView(name: fullName.isEmpty ? "?" : fullName, size: 96)
                    .padding(.vertical, 12)
                    .animation(.default, value: fullName)

                if let message = submission.bannerMessage {
                    ErrorBanner(message: message) { submission.bannerMessage = nil }
                }

                AuthTextField(title: "Full name", systemImage: "person.fill", text: $fullName, field: Field.name, focus: $focus,
                              error: errors[.name], contentType: .name, autocapitalization: .words, onSubmit: { focus = .phone })
                AuthTextField(title: "Phone number", systemImage: "phone.fill", text: $phone, field: Field.phone, focus: $focus,
                              error: errors[.phone], keyboard: .phonePad, contentType: .telephoneNumber)

                HStack {
                    Label(coordinator.currentUser?.email ?? "", systemImage: "envelope.fill")
                    Spacer()
                    Image(systemName: "lock.fill")
                }
                .font(.subheadline)
                .foregroundStyle(NexaColor.textSecondary)
                .padding(16)

                PrimaryButton(title: "Save Changes", systemImage: "checkmark", isLoading: submission.isLoading) {
                    Task { await save() }
                }
            }
            .padding(20)
            .shake(trigger: submission.failureCount)
        }
        .screenBackground()
        .navigationTitle("Edit Profile")
        .sensoryFeedback(.success, trigger: submission.successCount)
        .onAppear {
            fullName = coordinator.currentUser?.fullName ?? ""
            phone = coordinator.currentUser?.phone ?? ""
        }
    }

    private func save() async {
        errors[.name] = AuthValidator.fullNameError(fullName)
        errors[.phone] = AuthValidator.phoneError(phone)
        guard errors.isEmpty else {
            submission.fail()
            return
        }
        focus = nil
        if let user = await submission.run({ try await repository.updateProfile(fullName: fullName, phone: phone) }) {
            coordinator.updateUser(user)
            dismiss()
        }
    }
}

// MARK: - Change password

struct ChangePasswordView: View {
    private enum Field: Hashable { case current, new, confirm }

    private let repository: ProfileRepository
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?
    @State private var current = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var errors: [Field: String] = [:]
    @State private var submission = AuthSubmission()
    @State private var didChange = false

    init(dependencies: AppDependencies) {
        repository = dependencies.profile
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: didChange ? "checkmark.shield.fill" : "lock.rotation")
                    .font(.system(size: 56))
                    .foregroundStyle(didChange ? AnyShapeStyle(NexaColor.success) : AnyShapeStyle(NexaColor.primary))
                    .contentTransition(.symbolEffect(.replace))
                    .padding(.vertical, 16)

                if let message = submission.bannerMessage {
                    ErrorBanner(message: message) { submission.bannerMessage = nil }
                }

                AuthTextField(title: "Current password", systemImage: "lock.fill", text: $current, field: Field.current, focus: $focus,
                              error: errors[.current], isSecure: true, contentType: .password, onSubmit: { focus = .new })
                AuthTextField(title: "New password", systemImage: "key.fill", text: $new, field: Field.new, focus: $focus,
                              error: errors[.new], isSecure: true, contentType: .newPassword, onSubmit: { focus = .confirm })
                if !new.isEmpty {
                    PasswordStrengthMeter(strength: AuthValidator.strength(of: new)).padding(.horizontal, 6)
                }
                AuthTextField(title: "Confirm new password", systemImage: "key.fill", text: $confirm, field: Field.confirm, focus: $focus,
                              error: errors[.confirm], isSecure: true, contentType: .newPassword, submitLabel: .done)

                PrimaryButton(title: didChange ? "Password Updated" : "Update Password", systemImage: "checkmark", isLoading: submission.isLoading) {
                    Task { await save() }
                }
                .disabled(didChange)
            }
            .padding(20)
            .shake(trigger: submission.failureCount)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: new.isEmpty)
        }
        .screenBackground()
        .navigationTitle("Change Password")
        .sensoryFeedback(.success, trigger: didChange)
    }

    private func save() async {
        errors[.current] = AuthValidator.loginPasswordError(current)
        errors[.new] = AuthValidator.newPasswordError(new)
        errors[.confirm] = AuthValidator.confirmPasswordError(new, confirm)
        guard errors.isEmpty else {
            submission.fail()
            return
        }
        focus = nil
        let done: Bool? = await submission.run(
            unauthorizedMessage: "Your current password is incorrect.",
            onFieldErrors: { fieldErrors in errors[.new] = fieldErrors["new_password"] }
        ) {
            try await repository.changePassword(current: current, new: new)
            return true
        }
        if done == true {
            withAnimation { didChange = true }
            try? await Task.sleep(for: .seconds(1.2))
            dismiss()
        }
    }
}

// MARK: - Notification settings

struct NotificationSettingsView: View {
    // Non-sensitive preferences; sync with the backend once its preferences endpoint exists.
    @AppStorage("notify.bookings") private var bookings = true
    @AppStorage("notify.payments") private var payments = true
    @AppStorage("notify.reminders") private var reminders = true
    @AppStorage("notify.promotions") private var promotions = false

    var body: some View {
        Form {
            Section {
                toggle("Booking updates", "Requests, acceptances, and cancellations", symbol: "calendar.badge.checkmark", isOn: $bookings)
                toggle("Payments & refunds", "Receipts and refund status", symbol: "creditcard.fill", isOn: $payments)
                toggle("Trip reminders", "Pickup and return reminders", symbol: "alarm.fill", isOn: $reminders)
            } footer: {
                Text("Important account and security messages are always delivered.")
            }
            Section {
                toggle("Offers & promotions", "Festival deals and discounts", symbol: "gift.fill", isOn: $promotions)
            }
        }
        .tint(NexaColor.primary)
        .navigationTitle("Notifications")
    }

    private func toggle(_ title: LocalizedStringKey, _ subtitle: LocalizedStringKey, symbol: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(subtitle).font(.caption).foregroundStyle(NexaColor.textSecondary)
                }
            } icon: {
                Image(systemName: symbol)
                    .foregroundStyle(NexaColor.primary)
                    .symbolEffect(.bounce, value: isOn.wrappedValue)
            }
        }
        .sensoryFeedback(.selection, trigger: isOn.wrappedValue)
    }
}

// MARK: - Delete account

struct DeleteAccountView: View {
    private let repository: ProfileRepository
    @Environment(AppCoordinator.self) private var coordinator
    @FocusState private var isPasswordFocused: Bool?
    @State private var password = ""
    @State private var understands = false
    @State private var isConfirming = false
    @State private var submission = AuthSubmission()

    init(dependencies: AppDependencies) {
        repository = dependencies.profile
    }

    private let consequences = [
        ("person.crop.circle.badge.xmark", "Your profile and saved vehicles will be removed."),
        ("calendar.badge.exclamationmark", "Upcoming bookings will be cancelled per their policies."),
        ("doc.text.magnifyingglass", "Some records may be retained where required by law, such as payment history."),
        ("arrow.uturn.backward", "This can't be undone.")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(NexaColor.error)
                    .frame(maxWidth: .infinity)
                    .symbolEffect(.pulse)
                Text("Delete your account?")
                    .font(.title2.weight(.bold))
                    .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(consequences, id: \.1) { symbol, text in
                        Label(text, systemImage: symbol)
                            .font(.subheadline)
                            .foregroundStyle(NexaColor.textSecondary)
                    }
                }
                .cardStyle()

                if let message = submission.bannerMessage {
                    ErrorBanner(message: message) { submission.bannerMessage = nil }
                }

                AuthTextField(title: "Confirm with your password", systemImage: "lock.fill", text: $password, field: true,
                              focus: $isPasswordFocused, isSecure: true, contentType: .password, submitLabel: .done)

                Toggle("I understand this is permanent", isOn: $understands)
                    .tint(NexaColor.error)
                    .font(.subheadline.weight(.medium))

                SecondaryButton(title: "Delete My Account", systemImage: "trash.fill", tint: NexaColor.error) {
                    isConfirming = true
                }
                .disabled(!understands || password.isEmpty || submission.isLoading)
                .opacity(!understands || password.isEmpty ? 0.5 : 1)
            }
            .foregroundStyle(NexaColor.secondary)
            .padding(20)
            .shake(trigger: submission.failureCount)
        }
        .screenBackground()
        .navigationTitle("Delete Account")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("This permanently deletes your NexaRide account.", isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Delete Account", role: .destructive) {
                Task {
                    let done: Bool? = await submission.run(unauthorizedMessage: "Incorrect password.") {
                        try await repository.deleteAccount(password: password)
                        return true
                    }
                    if done == true { await coordinator.accountDeleted() }
                }
            }
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    let coordinator = AppCoordinator(dependencies: dependencies)
    coordinator.didAuthenticate(MockData.user)
    return NavigationStack {
        ProfileView(dependencies: dependencies)
            .appRouteDestinations(dependencies)
    }
    .environment(coordinator)
}
