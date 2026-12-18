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
            title: "Catch up more often.",
            message: "Remember to reach out to the people who matter. All of it stays on this phone.",
            showsAppName: true
        ) {
            // Decorative: a sample stamp, cancelled by a sample postmark.
            CancelledStampView(
                cnIdentifier: nil,
                displayName: "Kate Bell",
                avatarColor: "#FF6B6B",
                width: StampSize.onboardingHero.base,
                postmark: PostmarkContent(method: "TEXT", date: "NOV 21")
            )
        } content: {
            WelcomeRegisterSample()
        } secondary: {
            EmptyView()
        } primary: {
            OnboardingPrimaryButton(title: "Get started", action: viewModel.goToContactsPermission)
        }
        // The app's mark, not people: stays stamps in circle mode (#518).
        .environment(\.avatarStyle, .stamp)
    }
}

/// Welcome's register sample: stamps, names, the status in words and the
/// days column with "days" under each number. Decorative, hidden from
/// VoiceOver, and hidden at accessibility sizes like the hero. The names are
/// Apple's simulator sample contacts.
private struct WelcomeRegisterSample: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let rows: [WelcomeSampleRow.Model] = [
        .init(name: "Kate Bell", initials: "KB", colorHex: "#FF6B6B", status: "9 days past due", days: 30, isPastDue: true),
        .init(name: "Anna Haro", initials: "AH", colorHex: "#4ECDC4", status: "Due in 2 days", days: 12, isPastDue: false),
        .init(name: "Hank Zakroff", initials: "HZ", colorHex: "#FFD93D", status: "Due in 26 days", days: 4, isPastDue: false),
    ]

    var body: some View {
        if !dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows) { WelcomeSampleRow(model: $0) }
            }
            .accessibilityHidden(true)
        }
    }
}

/// One register row in the sample: the 30 pt stamp, 14 pt, the name over
/// the status, and the days column on the trailing edge.
private struct WelcomeSampleRow: View {
    struct Model: Identifiable {
        let name: String
        let initials: String
        let colorHex: String
        let status: String
        let days: Int
        let isPastDue: Bool
        var id: String { name }
    }

    let model: Model

    var body: some View {
        HStack(alignment: .top, spacing: StampSpacing.toTextInRows) {
            StampView(initials: model.initials, colorHex: model.colorHex, width: StampSize.onboardingSample.base)
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: model.name)
                        .font(DS.Typography.serif(.headline, .semibold))
                    Text(verbatim: model.status)
                        .font(.footnote)
                        .foregroundStyle(model.isPastDue ? DS.Colors.pastDue : DS.Colors.secondaryText)
                }
                Spacer(minLength: DS.Spacing.sm)
                daysColumn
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

    private var daysColumn: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(verbatim: "\(model.days)")
                .font(DS.Typography.serif(.title3))
                .monospacedDigit()
            Text(verbatim: "days")
                .font(DS.Typography.daysLabel)
        }
        .foregroundStyle(DS.Colors.secondaryText)
    }
}
