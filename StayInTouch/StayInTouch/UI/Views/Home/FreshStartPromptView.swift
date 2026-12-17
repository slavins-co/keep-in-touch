//
//  FreshStartPromptView.swift
//  KeepInTouch
//
//  The fresh-start prompt, in the onboarding step layout (P13, #465): a
//  leading column that scrolls at accessibility sizes, "Start fresh" pinned
//  as the ink capsule and "Not now" above it as an ink plain button. It stays
//  a full-screen cover (ruling: option 1), so leaving always takes an explicit
//  "Not now", which starts the 30-day hold (I19). "Start fresh" confirms first.
//

import SwiftUI

struct FreshStartPromptView: View {
    let reason: FreshStartDetector.Reason
    let onFreshStart: () async -> Void
    let onDismiss: () -> Void

    @State private var showConfirmation = false

    private static let facts: [LocalizedStringKey] = [
        "Resets the clock on all your contacts",
        "Touch history and groups are preserved",
        "Everything starts clean from today",
    ]

    var body: some View {
        OnboardingStepLayout(
            title: titleText,
            message: bodyText
        ) {
            OnboardingStepStamp()
        } content: {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                ForEach(Self.facts.indices, id: \.self) { index in
                    Text(Self.facts[index])
                        .font(DS.Typography.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } secondary: {
            OnboardingSecondaryButton(
                title: "Not now",
                hint: "Dismisses this suggestion for 30 days",
                action: onDismiss
            )
        } primary: {
            OnboardingPrimaryButton(
                title: "Start fresh",
                hint: "Opens confirmation before resetting"
            ) {
                showConfirmation = true
            }
        }
        .tint(DS.Colors.ink)
        .confirmationDialog(
            "Start fresh?",
            isPresented: $showConfirmation,
            titleVisibility: .visible
        ) {
            Button("Reset the clock", role: .destructive) {
                Task { await onFreshStart() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This resets the clock on all your contacts so everything starts clean from today. Your history, groups and frequencies stay as they are.")
        }
    }

    // MARK: - Copy

    private var titleText: String {
        switch reason {
        case .inactive, .both: return "Welcome back"
        case .overwhelmed:     return "Feeling behind?"
        }
    }

    private var bodyText: String {
        switch reason {
        case .inactive:
            return "Looks like you've been away for a while. Want to reset the clock on all your contacts and start fresh from today?"
        case .overwhelmed:
            return "Most of your contacts are past due. Want to reset the clock and start fresh from today?"
        case .both:
            return "Looks like you've been away and things have piled up. Want to reset the clock on all your contacts and start fresh?"
        }
    }
}
