//
//  NotificationsPermissionView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Last onboarding step. Its primary button carries the one signature
/// moment: when onboarding completes with notifications granted, the trailing
/// arrow becomes a checkmark with a success haptic, then ContentView
/// cross-fades to Home. A denial in the system prompt finishes without it.
struct NotificationsPermissionView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepLayout(
            title: "Get a nudge when it's time",
            message: "Keep In Touch reminds you when someone is due for a hello. You can change this anytime in Settings."
        ) {
            OnboardingHeroSymbol(systemName: "bell.badge")
        } actions: {
            Button(action: allowNotifications) {
                FinishButtonLabel(title: "Continue", isFinished: viewModel.celebratesFinish)
            }
            .buttonStyle(.borderedProminent)
            .onInkProminentLabel()
            // No "Not Now" and a neutral "Continue": App Review (5.1.1(iv))
            // expects a pre-permission screen to always lead to the system
            // prompt. Declining there still finishes onboarding.
        }
        // Not `.disabled`: a greyed-out button would mute the finish moment.
        // The view model also guards against a second request.
        .allowsHitTesting(!viewModel.isImporting && !viewModel.isCompleting)
        .sensoryFeedback(.success, trigger: viewModel.celebratesFinish) { _, celebrates in
            celebrates
        }
    }

    private func allowNotifications() {
        Task { await viewModel.requestNotificationsPermission() }
    }
}

/// The finish button title with a trailing arrow that becomes a checkmark when
/// onboarding finishes. The symbol replace honors Reduce Motion through
/// `.motion(_:value:)`: with it on, the checkmark simply appears.
private struct FinishButtonLabel: View {
    let title: String
    let isFinished: Bool

    var body: some View {
        HStack(spacing: DS.Spacing.sm) {
            Text(title)
            Image(systemName: isFinished ? "checkmark" : "arrow.right")
                .contentTransition(.symbolEffect(.replace))
                .motion(Motion.quick, value: isFinished)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }
}
