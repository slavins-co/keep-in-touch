//
//  ContactsPermissionView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Explains what the app reads from Contacts before the system prompt.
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

            Button(action: viewModel.skipContactsPermission) {
                OnboardingSecondaryLabel(title: "Not Now")
            }
            .buttonStyle(.borderless)
        }
    }

    private func requestAccess() {
        Task { await viewModel.requestContactsPermission() }
    }
}
