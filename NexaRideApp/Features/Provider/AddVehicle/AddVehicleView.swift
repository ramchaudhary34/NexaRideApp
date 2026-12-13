//
//  AddVehicleView.swift
//  NexaRideApp
//

import PhotosUI
import SwiftUI

struct AddVehicleView: View {
    private let repository: ProviderRepository

    @State private var draft = VehicleDraft()
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var documentItems: [PhotosPickerItem] = []
    @State private var submission = AuthSubmission()
    @State private var didSubmit = false
    @State private var showsValidation = false
    @Environment(\.dismiss) private var dismiss

    init(dependencies: AppDependencies) {
        repository = dependencies.provider
    }

    private var validationErrors: [String] {
        var errors: [String] = []
        if draft.brand.trimmingCharacters(in: .whitespaces).isEmpty { errors.append("Brand is required.") }
        if draft.model.trimmingCharacters(in: .whitespaces).isEmpty { errors.append("Model is required.") }
        if draft.registrationNumber.trimmingCharacters(in: .whitespaces).isEmpty { errors.append("Registration number is required.") }
        if (Int(draft.priceRupees) ?? 0) <= 0 { errors.append("Enter a rental price.") }
        if draft.pickupLocation.trimmingCharacters(in: .whitespaces).isEmpty { errors.append("Pickup location is required.") }
        if draft.images.isEmpty { errors.append("Add at least one photo.") }
        if draft.documents.isEmpty { errors.append("Upload the registration document (bluebook).") }
        return errors
    }

    var body: some View {
        Form {
            if showsValidation && !validationErrors.isEmpty {
                Section {
                    ForEach(validationErrors, id: \.self) { error in
                        Label(error, systemImage: "exclamationmark.circle.fill").foregroundStyle(NexaColor.error)
                    }
                    .font(.footnote)
                }
            }
            if let message = submission.bannerMessage {
                Text(message).foregroundStyle(NexaColor.error)
            }

            Section("Photos") {
                photoStrip
                PhotosPicker(selection: $photoItems, maxSelectionCount: 8, matching: .images) {
                    Label(draft.images.isEmpty ? "Add photos" : "Change photos", systemImage: "photo.badge.plus")
                }
            }

            Section("Vehicle") {
                Picker("Category", selection: $draft.type) {
                    ForEach(VehicleType.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                TextField("Brand (e.g. Hyundai)", text: $draft.brand)
                TextField("Model (e.g. Creta)", text: $draft.model)
                Stepper("Year: \(String(draft.year))", value: $draft.year, in: 1995...Calendar.current.component(.year, from: .now) + 1)
                TextField("Registration number", text: $draft.registrationNumber)
                    .textInputAutocapitalization(.characters)
                TextField("Description", text: $draft.description, axis: .vertical)
                    .lineLimit(3...6)
            }

            Section("Specifications") {
                Picker("Transmission", selection: $draft.transmission) {
                    ForEach(Transmission.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Fuel type", selection: $draft.fuelType) {
                    ForEach(FuelType.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Stepper("Seats: \(draft.seats)", value: $draft.seats, in: 1...20)
            }

            Section {
                HStack {
                    Text("NPR")
                        .foregroundStyle(NexaColor.textSecondary)
                    TextField("Price", text: $draft.priceRupees)
                        .keyboardType(.numberPad)
                }
                Picker("Per", selection: $draft.pricingUnit) {
                    ForEach(PricingUnit.allCases, id: \.self) { Text($0.title.capitalized).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Pricing")
            } footer: {
                Text("Platform fees are deducted from payouts. You'll see the breakdown in Earnings.")
            }

            Section("Pickup") {
                TextField("Pickup location (e.g. Thamel Chowk)", text: $draft.pickupLocation)
                Picker("City", selection: $draft.city) {
                    ForEach(["Kathmandu", "Lalitpur", "Bhaktapur", "Pokhara", "Chitwan"], id: \.self) { Text($0) }
                }
            }

            Section {
                PhotosPicker(selection: $documentItems, maxSelectionCount: 4, matching: .images) {
                    Label(
                        draft.documents.isEmpty ? "Upload bluebook & insurance" : "\(draft.documents.count) document(s) attached",
                        systemImage: draft.documents.isEmpty ? "doc.badge.plus" : "checkmark.circle.fill"
                    )
                }
                TextField("Insurance provider (optional)", text: $draft.insuranceProvider)
            } header: {
                Text("Documents")
            } footer: {
                Text("Documents are reviewed by NexaRide before your listing goes live.")
            }

            Section {
                PrimaryButton(title: didSubmit ? "Submitted for Review" : "Submit Listing", systemImage: didSubmit ? "checkmark" : "paperplane.fill", isLoading: submission.isLoading) {
                    Task { await submit() }
                }
                .disabled(didSubmit)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .navigationTitle("Add Vehicle")
        .animation(.default, value: showsValidation)
        .animation(.default, value: draft.images.count)
        .shake(trigger: submission.failureCount)
        .sensoryFeedback(.error, trigger: submission.failureCount)
        .sensoryFeedback(.success, trigger: didSubmit)
        .task(id: photoItems) { draft.images = await load(photoItems) }
        .task(id: documentItems) { draft.documents = await load(documentItems) }
    }

    @ViewBuilder
    private var photoStrip: some View {
        if !draft.images.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Array(draft.images.enumerated()), id: \.offset) { index, data in
                        if let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 90, height: 90)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(alignment: .topLeading) {
                                    if index == 0 {
                                        Text("Cover")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6).padding(.vertical, 3)
                                            .background(NexaColor.primary, in: Capsule())
                                            .padding(6)
                                    }
                                }
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    /// Loads picked images as JPEG data, downscaled to keep uploads small.
    private func load(_ items: [PhotosPickerItem]) async -> [Data] {
        var result: [Data] = []
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { continue }
            let maxSide: CGFloat = 1_600
            let scale = min(1, maxSide / max(image.size.width, image.size.height))
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
            if let jpeg = resized.jpegData(compressionQuality: 0.8) { result.append(jpeg) }
        }
        return result
    }

    private func submit() async {
        showsValidation = true
        guard validationErrors.isEmpty else {
            submission.fail()
            return
        }
        if await submission.run({ try await repository.addVehicle(draft) }) != nil {
            didSubmit = true
            try? await Task.sleep(for: .seconds(1.2))
            dismiss()
        }
    }
}

#Preview {
    NavigationStack {
        AddVehicleView(dependencies: .preview())
    }
}
