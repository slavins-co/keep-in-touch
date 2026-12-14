//
//  ContactsRequiredView.swift
//  KeepInTouch
//
//  Created by Codex on 2/3/26.
//

import SwiftUI

struct ContactsRequiredView: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: DS.Spacing.xxl) {
            Spacer()

            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(DS.Typography.onboardingIcon)
                .foregroundStyle(DS.Colors.accent)

            VStack(spacing: DS.Spacing.md) {
                Text("Contacts Power the App")
                    .font(DS.Typography.title)
                    .multilineTextAlignment(.center)

                Text("Keep In Touch needs your contacts to track check-ins and reminders. You can enable access later in Settings.")
                    .font(DS.Typography.metadata)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .multilineTextAlignment(.center)
            }

            Toggle("Use demo data for now", isOn: $viewModel.useDemoData)
                .toggleStyle(.switch)
                .tint(DS.Colors.accent)
                .padding(.horizontal)

            Button {
                Task { await viewModel.enableContactsFromRequired() }
            } label: {
                Text(viewModel.contactsAccessNeedsSettings ? "Open Settings" : "Enable Contacts Now")
            }
            .buttonStyle(OnboardingPrimaryButtonStyle())
            .accessibilityHint(viewModel.contactsAccessNeedsSettings ? "Opens the Settings app to allow Contacts access" : "Asks for access to your contacts")
            .padding(.horizontal)

            Button {
                viewModel.continueFromContactsRequired()
            } label: {
                Text("Continue")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .foregroundStyle(DS.Colors.secondaryText)
            .padding(.horizontal)

            Spacer()
        }
        .padding()
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.refreshContactsAccessStatus()
            }
        }
    }
}
