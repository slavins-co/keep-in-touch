//
//  PersonHeroStatusView.swift
//  KeepInTouch
//
//  Person detail's status block (#407, P17): the New York headline, brick
//  when past due or due today, over the SF Pro body in secondaryText. After
//  a log the words change in place with a numeric-text transition (no
//  animation with Reduce Motion). Paused adds Resume as an ink text button.
//

import SwiftUI

struct PersonHeroStatusView: View {
    let lines: PersonHeroSection.StatusLines
    var isPaused = false
    var onResume: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            words
            if isPaused {
                InkTextButton(title: "Resume", action: onResume)
                    .accessibilityLabel("Resume tracking")
                    .accessibilityHint("Asks when you last connected")
            }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            if let headline = lines.headline {
                Text(headline)
                    .font(DS.Typography.statusHeadline)
                    .foregroundStyle(lines.isOverdue ? DS.Colors.pastDue : DS.Colors.primaryText)
            }
            Text(lines.body)
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.secondaryText)
        }
        .monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(.numericText())
        .motion(Motion.quick, value: lines)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.accessibilityText)
    }
}

/// "Contact unavailable" under the status (P17): an outline warning glyph
/// in secondaryText, one line of why, then Link to Contact and Remove as
/// ink text buttons, Link first. Remove still asks first (I17).
struct PersonUnavailableBlock: View {
    var onLinkContact: () -> Void
    var onRemove: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Label {
                Text("Contact unavailable")
                    .font(DS.Typography.ledgerMethod)
                    .foregroundStyle(DS.Colors.primaryText)
            } icon: {
                Image(systemName: Symbols.warning)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
            Text("This contact may have been deleted or merged.")
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            buttonsLayout {
                InkTextButton(title: "Link to Contact", action: onLinkContact)
                    .accessibilityLabel("Link to Contact")
                    .accessibilityHint("Opens the contact picker to reconnect this person")
                InkTextButton(title: "Remove", action: onRemove)
                    .accessibilityLabel("Remove from Keep In Touch")
                    .accessibilityHint("Asks before removing")
            }
        }
    }

    private var buttonsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.block))
    }
}

/// "Not linked to Contacts." under the status (#571): one quiet line, then
/// Link to Contact as an ink text button. No warning glyph: nothing went wrong.
struct PersonUnlinkedBlock: View {
    var onLinkContact: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text("Not linked to Contacts.")
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            InkTextButton(title: "Link to Contact", action: onLinkContact)
                .accessibilityLabel("Link to Contact")
                .accessibilityHint("Opens the contact picker to link this person")
        }
    }
}

/// An ink text button sized to its label, with a 44 pt target (DESIGN.md
/// Touch targets): Resume, Link to Contact, Remove.
struct InkTextButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.button)
                .frame(minHeight: DS.Spacing.tapTarget, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(DS.Colors.ink)
    }
}
