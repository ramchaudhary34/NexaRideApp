//
//  ProviderRegistrationView.swift
//  NexaRideApp
//
//  Restricted provider features unlock only after backend approval (PRD §14.1).
//

import PhotosUI
import SwiftUI

struct ProviderRegistrationView: View {
    private enum Field: Hashable { case business, email, phone, address, pan }

    private let dependencies: AppDependencies
    @Environment(AppCoordinator.self) private var coordinator
    @FocusState private var focus: Field?

    @State private var businessName = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var address = ""
    @State private var city = "Kathmandu"
    @State private var pan = ""
    @State private var documentItems: [PhotosPickerItem] = []
    @State private var errors: [Field: String] = [:]
    @State private var documentsError: String?
    @State private var submission = AuthSubmission()
    @State private var submittedProfile: ProviderProfile?

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    var body: some View {
        ScrollView {
            if let profile = submittedProfile {
                submitted(profile)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else {
                form
            }
        }
        .screenBackground()
        .navigationTitle("Become a Provider")
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: submittedProfile)
        .sensoryFeedback(.success, trigger: submittedProfile != nil)
        .onAppear {
            email = coordinator.currentUser?.email ?? ""
            phone = coordinator.currentUser?.phone ?? ""
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "briefcase.fill")
                    .font(.title2)
                    .foregroundStyle(NexaColor.primary)
                    .frame(width: 56, height: 56)
                    .background(NexaColor.primarySoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Earn with your vehicles").font(.headline)
                    Text("Verification usually takes 1–2 working days.")
                        .font(.caption)
                        .foregroundStyle(NexaColor.textSecondary)
                }
            }
            .foregroundStyle(NexaColor.secondary)
            .padding(.bottom, 6)

            if let message = submission.bannerMessage {
                ErrorBanner(message: message) { submission.bannerMessage = nil }
            }

            AuthTextField(title: "Full or business name", systemImage: "building.2.fill", text: $businessName, field: Field.business, focus: $focus,
                          error: errors[.business], contentType: .organizationName, autocapitalization: .words, onSubmit: { focus = .email })
            AuthTextField(title: "Email", systemImage: "envelope.fill", text: $email, field: Field.email, focus: $focus,
                          error: errors[.email], keyboard: .emailAddress, contentType: .emailAddress, onSubmit: { focus = .phone })
            AuthTextField(title: "Phone number", systemImage: "phone.fill", text: $phone, field: Field.phone, focus: $focus,
                          error: errors[.phone], keyboard: .phonePad, contentType: .telephoneNumber)
            AuthTextField(title: "Address", systemImage: "mappin.and.ellipse", text: $address, field: Field.address, focus: $focus,
                          error: errors[.address], contentType: .fullStreetAddress, autocapitalization: .words, onSubmit: { focus = .pan })
            HStack {
                Label("City", systemImage: "building.2.crop.circle")
                    .foregroundStyle(NexaColor.textSecondary)
                Spacer()
                Picker("City", selection: $city) {
                    ForEach(["Kathmandu", "Lalitpur", "Bhaktapur", "Pokhara", "Chitwan"], id: \.self) { Text($0) }
                }
                .tint(NexaColor.primary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(NexaColor.surface.opacity(0.75), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            AuthTextField(title: "PAN / VAT number (businesses)", systemImage: "number", text: $pan, field: Field.pan, focus: $focus,
                          keyboard: .numberPad, submitLabel: .done)

            PhotosPicker(selection: $documentItems, maxSelectionCount: 4, matching: .images) {
                HStack(spacing: 12) {
                    Image(systemName: documentItems.isEmpty ? "doc.viewfinder.fill" : "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(documentItems.isEmpty ? NexaColor.primary : NexaColor.success)
                        .contentTransition(.symbolEffect(.replace))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(documentItems.isEmpty ? "Upload ID documents" : "\(documentItems.count) document(s) selected")
                            .font(.headline)
                            .foregroundStyle(NexaColor.secondary)
                        Text("Citizenship (front & back), business registration if applicable")
                            .font(.caption)
                            .foregroundStyle(NexaColor.textSecondary)
                    }
                    Spacer()
                }
                .cardStyle()
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(documentsError == nil ? Color.clear : NexaColor.error, lineWidth: 1.5)
                }
            }
            if let documentsError {
                Text(documentsError).font(.caption.weight(.medium)).foregroundStyle(NexaColor.error)
            }

            PrimaryButton(title: "Submit for Verification", systemImage: "checkmark.shield.fill", isLoading: submission.isLoading) {
                Task { await submit() }
            }
            .padding(.top, 8)
        }
        .padding(20)
        .shake(trigger: submission.failureCount)
    }

    private func submitted(_ profile: ProviderProfile) -> some View {
        VStack(spacing: 18) {
            Image(systemName: "hourglass.circle.fill")
                .font(.system(size: 88))
                .foregroundStyle(NexaColor.primary)
                .symbolEffect(.rotate, options: .repeat(.periodic(delay: 1.5)))
                .padding(.top, 40)
            Text("Application submitted")
                .font(.title.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
            StatusBadge(title: profile.verificationStatus.title, tone: profile.verificationStatus.tone, symbol: "clock.fill")
            Text("We're reviewing \(profile.businessName). You'll get a notification once you're approved to list vehicles.")
                .multilineTextAlignment(.center)
                .foregroundStyle(NexaColor.textSecondary)
        }
        .padding(24)
    }

    private func submit() async {
        errors[.business] = AuthValidator.fullNameError(businessName)
        errors[.email] = AuthValidator.emailError(email)
        errors[.phone] = AuthValidator.phoneError(phone)
        errors[.address] = address.trimmingCharacters(in: .whitespaces).isEmpty ? "Enter your address." : nil
        documentsError = documentItems.isEmpty ? "Upload at least one ID document." : nil
        guard errors.isEmpty, documentsError == nil else {
            submission.fail()
            return
        }

        focus = nil
        let registration = ProviderRegistration(
            businessName: businessName, email: email, phone: phone, address: address,
            city: city, panNumber: pan.isEmpty ? nil : pan
        )
        if let profile = await submission.run({ try await dependencies.provider.register(registration) }) {
            submittedProfile = profile
            // Refresh roles from the backend rather than assuming the provider role locally.
            if let user = try? await dependencies.authRepository.fetchCurrentUser() {
                coordinator.updateUser(user)
            }
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    let coordinator = AppCoordinator(dependencies: dependencies)
    coordinator.didAuthenticate(MockData.user)
    return NavigationStack {
        ProviderRegistrationView(dependencies: dependencies)
    }
    .environment(coordinator)
}
