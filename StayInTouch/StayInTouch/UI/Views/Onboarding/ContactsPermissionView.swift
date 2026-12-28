//
//  ContactsPermissionView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Explains what the app reads from Contacts before the system prompt.
/// Its only action leads to that prompt.
struct ContactsPermissionView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepLayout(
            title: "Choose your people",
            message: "Names, birthdays and photos come from Contacts. They never leave this phone.",
            footnote: "Phone numbers and emails are looked up when you open someone's page, and never stored."
        ) {
            OnboardingStepStamp()
        } primary: {
            OnboardingPrimaryButton(title: "Continue", action: requestAccess)
            // No "Not Now": App Review (5.1.1(iv)) expects a pre-permission
            // screen to always lead to the system prompt. Declining there
            // still reaches Contacts Required (sample data or continue without).
        }
    }

    private func requestAccess() {
        Task { await viewModel.requestContactsPermission() }
    }
}
