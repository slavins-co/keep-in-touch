//
//  OnboardingStepLayout.swift
//  KeepInTouch
//
//  Shared layout for the onboarding hero screens (Welcome, Contacts,
//  Notifications; issue #401). Everything sits on one leading edge: the hero
//  symbol, the title, the body and the buttons. The content scrolls, so
//  nothing truncates at accessibility text sizes; the buttons stay pinned at
//  the bottom.
//

import SwiftUI

struct OnboardingStepLayout<Hero: View, Content: View, Actions: View>: View {
    /// Readable column width, also the cap on the full-width button.
    static var columnWidth: CGFloat { 420 }

    let title: String
    let message: String
    var titleFont: Font = DS.Typography.onboardingTitle
    @ViewBuilder let hero: Hero
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xxxl) {
                hero
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    Text(title)
                        .font(titleFont)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(DS.Typography.body)
                        .foregroundStyle(DS.Colors.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)

                content
            }
            .frame(maxWidth: Self.columnWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, DS.Spacing.xxl)
            .padding(.top, DS.Spacing.xxxl)
            .padding(.bottom, DS.Spacing.xxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(DS.Colors.paper)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: DS.Spacing.sm) {
                actions
            }
            .controlSize(.large)
            .frame(maxWidth: Self.columnWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, DS.Spacing.xxl)
            .padding(.top, DS.Spacing.sm)
            .padding(.bottom, DS.Spacing.lg)
            .background(DS.Colors.paper)
        }
    }
}

extension OnboardingStepLayout where Content == EmptyView {
    init(
        title: String,
        message: String,
        titleFont: Font = DS.Typography.onboardingTitle,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder actions: () -> Actions
    ) {
        self.init(
            title: title,
            message: message,
            titleFont: titleFont,
            hero: hero,
            content: { EmptyView() },
            actions: actions
        )
    }
}

/// Hero SF Symbol for the permission screens: hierarchical, in the accent,
/// 64pt at the default text size and scaling with Dynamic Type.
struct OnboardingHeroSymbol: View {
    let systemName: String

    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 64

    var body: some View {
        Image(systemName: systemName)
            .symbolRenderingMode(.hierarchical)
            .font(.system(size: min(size, 120)))
            .foregroundStyle(.tint)
    }
}

/// Full-width primary button label for the onboarding screens.
struct OnboardingPrimaryLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .frame(maxWidth: .infinity)
    }
}

/// Label for the borderless secondary actions, which add no padding of their
/// own and would otherwise be one text line tall.
struct OnboardingSecondaryLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .frame(maxWidth: .infinity, minHeight: DS.Spacing.tapTarget)
            .contentShape(Rectangle())
    }
}
