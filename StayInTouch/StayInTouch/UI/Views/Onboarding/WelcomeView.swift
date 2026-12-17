//
//  WelcomeView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// First onboarding screen (P22): the stamp as the hero, the app name in ink,
/// the title and the description, then a decorative register sample.
struct WelcomeView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepLayout(
            title: "Whose turn is it to reach out?",
            message: "Remember to reach out to the people who matter. All of it stays on this phone.",
            showsAppName: true
        ) {
            // Uncancelled until the postmark component (#454) lands; then the
            // hero takes the cancelled stamp DESIGN.md names.
            StampView(initials: "KB", colorHex: "#FF6B6B", width: StampSize.onboardingHero.base)
        } content: {
            WelcomeRegisterSample()
        } secondary: {
            EmptyView()
        } primary: {
            OnboardingPrimaryButton(title: "Get started", action: viewModel.goToContactsPermission)
        }
    }
}

/// Welcome's register sample: stamps, names, the status in words and the
/// days column with "days" under each number. Decorative, hidden from
/// VoiceOver. The names are Apple's simulator sample contacts.
private struct WelcomeRegisterSample: View {
    private struct Row: Identifiable {
        let name: String
        let initials: String
        let colorHex: String
        let status: String
        let days: Int
        let isPastDue: Bool
        var id: String { name }
    }

    private let rows: [Row] = [
        Row(name: "Kate Bell", initials: "KB", colorHex: "#FF6B6B", status: "9 days past due", days: 30, isPastDue: true),
        Row(name: "Anna Haro", initials: "AH", colorHex: "#4ECDC4", status: "Due in 2 days", days: 12, isPastDue: false),
        Row(name: "Hank Zakroff", initials: "HZ", colorHex: "#FFD93D", status: "Due in 26 days", days: 4, isPastDue: false),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows) { row in
                HStack(alignment: .top, spacing: StampSpacing.toTextInRows) {
                    StampView(initials: row.initials, colorHex: row.colorHex, width: StampSize.onboardingSample.base)
                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: row.name)
                                .font(DS.Typography.serif(.headline, .semibold))
                            Text(verbatim: row.status)
                                .font(.footnote)
                                .foregroundStyle(row.isPastDue ? DS.Colors.pastDue : DS.Colors.secondaryText)
                        }
                        Spacer(minLength: DS.Spacing.sm)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(verbatim: "\(row.days)")
                                .font(DS.Typography.serif(.title3))
                                .monospacedDigit()
                                .foregroundStyle(DS.Colors.secondaryText)
                            Text(verbatim: "days")
                                .font(DS.Typography.daysLabel)
                                .foregroundStyle(DS.Colors.secondaryText)
                        }
                    }
                }
                .padding(.vertical, 10)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(DS.Colors.separator)
                        .frame(height: 0.5)
                        .padding(.leading, StampSize.onboardingSample.base + StampSpacing.toTextInRows)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
