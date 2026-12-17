//
//  NotificationsPermissionView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Last onboarding step. "Continue" leads to the system prompt; once the
/// finish runs, the button gives way to a disabled capsule with progress,
/// "Finishing setup" (P22). Not while the prompt is up: the user hasn't
/// answered yet. When onboarding completes with
/// notifications granted, a success haptic plays, then ContentView
/// cross-fades to Home.
struct NotificationsPermissionView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepLayout(
            title: "Get a nudge when it's time",
            message: "A nudge when it's time to reach out. Change it anytime in Settings."
        ) {
            OnboardingStepStamp()
        } primary: {
            OnboardingPrimaryButton(
                title: "Continue",
                busy: viewModel.isCompleting ? "Finishing setup" : nil,
                action: allowNotifications
            )
            // No "Not Now" and a neutral "Continue": App Review (5.1.1(iv))
            // expects a pre-permission screen to always lead to the system
            // prompt. Declining there still finishes onboarding.
        }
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
