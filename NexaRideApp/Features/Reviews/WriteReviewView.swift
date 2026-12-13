//
//  WriteReviewView.swift
//  NexaRideApp
//

import SwiftUI

struct WriteReviewView: View {
    let booking: Booking
    private let repository: BookingRepository

    @State private var rating = 0
    @State private var comment = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var didSubmit = false
    @Environment(\.dismiss) private var dismiss

    init(booking: Booking, dependencies: AppDependencies) {
        self.booking = booking
        self.repository = dependencies.bookings
    }

    private var ratingLabel: String {
        ["Tap to rate", "Poor", "Fair", "Good", "Great", "Excellent!"][rating]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    VehicleImageView(vehicle: booking.vehicle, cornerRadius: 20, symbolSize: 36)
                        .frame(width: 96, height: 80)
                    Text("How was your \(booking.vehicle.name)?")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(NexaColor.secondary)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 12) {
                        ForEach(1...5, id: \.self) { star in
                            Button {
                                rating = star
                            } label: {
                                Image(systemName: star <= rating ? "star.fill" : "star")
                                    .font(.system(size: 36))
                                    .foregroundStyle(star <= rating ? NexaColor.warning : NexaColor.textSecondary.opacity(0.4))
                                    .scaleEffect(star == rating ? 1.2 : 1)
                                    .symbolEffect(.bounce, value: rating >= star)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(star) star\(star == 1 ? "" : "s")")
                        }
                    }
                    .animation(.spring(response: 0.3, dampingFraction: 0.5), value: rating)
                    .sensoryFeedback(.selection, trigger: rating)

                    Text(ratingLabel)
                        .font(.headline)
                        .foregroundStyle(rating == 0 ? NexaColor.textSecondary : NexaColor.primary)
                        .contentTransition(.opacity)

                    TextField("Share details about the vehicle and pickup experience", text: $comment, axis: .vertical)
                        .lineLimit(4...8)
                        .padding(14)
                        .background(NexaColor.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                    if let errorMessage {
                        Text(errorMessage).font(.footnote).foregroundStyle(NexaColor.error)
                    }

                    PrimaryButton(title: didSubmit ? "Thank you!" : "Submit Review", systemImage: didSubmit ? "heart.fill" : "paperplane.fill", isLoading: isSubmitting) {
                        Task { await submit() }
                    }
                    .disabled(rating == 0 || didSubmit)
                    .opacity(rating == 0 ? 0.5 : 1)
                }
                .padding(24)
            }
            .screenBackground()
            .navigationTitle("Write a Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .sensoryFeedback(.success, trigger: didSubmit)
        }
    }

    private func submit() async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            try await repository.submitReview(bookingId: booking.id, rating: rating, comment: comment)
            didSubmit = true
            try? await Task.sleep(for: .seconds(1))
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    WriteReviewView(booking: MockData.bookings[4], dependencies: .preview())
}
