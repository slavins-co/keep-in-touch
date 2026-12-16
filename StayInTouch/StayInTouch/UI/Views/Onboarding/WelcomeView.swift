//
//  WelcomeView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// First onboarding screen: what the app does, in three plain rows.
struct WelcomeView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepLayout(
            title: "Keep In Touch",
            message: "Tells you when it's time to say hello to the people who matter. All of it stays on this phone."
        ) {
            // The app icon is not in the asset catalog as an image set, so the
            // hero is the app's own people symbol.
            OnboardingHeroSymbol(systemName: Symbols.people)
        } content: {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                WelcomeFeatureRow(systemImage: Symbols.people, text: "See who you haven't talked to lately")
                WelcomeFeatureRow(systemImage: Symbols.bell, text: "Get a gentle reminder when it's time")
                WelcomeFeatureRow(systemImage: Symbols.lock, text: "Your people and notes stay on this device")
            }
        } actions: {
            Button(action: viewModel.goToContactsPermission) {
                OnboardingPrimaryLabel(title: "Get started")
            }
            .buttonStyle(.borderedProminent)
            .onInkProminentLabel()
        }
    }
}

/// One plain feature row: an outline symbol in `secondaryText` on a fixed
/// column, so the three lines of text share one edge.
private struct WelcomeFeatureRow: View {
    let systemImage: String
    let text: String

    @ScaledMetric(relativeTo: .body) private var iconColumn: CGFloat = 28

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.md) {
            Image(systemName: systemImage)
                .foregroundStyle(DS.Colors.secondaryText)
                .frame(width: iconColumn)
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.body)
    }
}
