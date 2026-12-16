//
//  ContactsRequiredView.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import SwiftUI
import UIKit

/// Shown when Contacts was skipped or denied. After a denial the system
/// prompt cannot reappear, so the primary action opens Settings; otherwise it
/// asks again. Sample data lets the user look around first, or they can go on
/// without contacts. Coming back from Settings re-reads the status.
struct ContactsRequiredView: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let needsSettings = viewModel.contactsAccessNeedsSettings

        OnboardingStepLayout(
            title: "Keep In Touch starts with Contacts",
            message: needsSettings
                ? "Your list is built from the people in Contacts. Turn on access in Settings, or try the app with sample data first."
                : "Your list is built from the people in Contacts. Allow access, or try the app with sample data first."
        ) {
            OnboardingHeroSymbol(systemName: "person.crop.rectangle.stack")
        } actions: {
            Button {
                primaryAction(needsSettings: needsSettings)
            } label: {
                OnboardingPrimaryLabel(title: needsSettings ? "Open Settings" : "Allow Access")
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(DS.Colors.onInk)

            Button(action: continueWithSampleData) {
                OnboardingSecondaryLabel(title: "Try with sample data")
            }
            .buttonStyle(.borderless)

            Button(action: viewModel.continueWithoutContacts) {
                OnboardingSecondaryLabel(title: "Continue without contacts")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(DS.Colors.secondaryText)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await viewModel.contactsAuthorizationMayHaveChanged() }
        }
    }

    private func primaryAction(needsSettings: Bool) {
        if needsSettings {
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            openURL(url)
        } else {
            Task { await viewModel.requestContactsPermissionFromRequired() }
        }
    }

    private func continueWithSampleData() {
        viewModel.useDemoData = true
        viewModel.continueFromContactsRequired()
    }
}
