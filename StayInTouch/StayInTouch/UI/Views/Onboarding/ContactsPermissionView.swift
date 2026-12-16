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
            message: "Keep In Touch reads names, nicknames, companies, birthdays and photos from your contacts, and looks up phone numbers and emails when you reach out. Your contacts are never sent to us."
        ) {
            OnboardingHeroSymbol(systemName: "person.crop.rectangle.stack")
        } actions: {
            Button(action: requestAccess) {
                OnboardingPrimaryLabel(title: "Continue")
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(DS.Colors.onInk)
            // No "Not Now": App Review (5.1.1(iv)) expects a pre-permission
            // screen to always lead to the system prompt. Declining there
            // still reaches Contacts Required (sample data or continue without).
        }
    }

    private func requestAccess() {
        Task { await viewModel.requestContactsPermission() }
    }
}
