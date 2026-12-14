//
//  PersonHeroStatusView.swift
//  KeepInTouch
//
//  The hero's two plain status lines (#407). After logging, the text changes
//  in place with a numeric-text transition (no animation with Reduce Motion).
//

import SwiftUI

struct PersonHeroStatusView: View {
    let lines: PersonHeroSection.StatusLines

    var body: some View {
        VStack(spacing: DS.Spacing.xs) {
            Text(lines.lastTalked)
                .font(.subheadline)
                .foregroundStyle(DS.Colors.secondaryText)

            if let nextDue = lines.nextDue {
                Text(nextDue)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(lines.isOverdue ? DS.Colors.overdueText : DS.Colors.primaryText)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(.numericText())
        .motion(value: lines)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.accessibilityText)
    }
}
