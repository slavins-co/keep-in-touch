//
//  PersonHeroStatusView.swift
//  KeepInTouch
//
//  The hero's two plain status lines (#407). After logging, the text changes
//  in place with a numeric-text transition (no animation with Reduce Motion).
//  The due line is the New York status headline, brick when past due or due
//  today (#446, #447); digits are tabular so the count doesn't jitter.
//

import SwiftUI

struct PersonHeroStatusView: View {
    let lines: PersonHeroSection.StatusLines

    var body: some View {
        VStack(spacing: DS.Spacing.xs) {
            Text(lines.lastInTouch)
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.secondaryText)

            if let nextDue = lines.nextDue {
                Text(nextDue)
                    .font(DS.Typography.statusHeadline)
                    .foregroundStyle(lines.isOverdue ? DS.Colors.pastDue : DS.Colors.primaryText)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(.numericText())
        .motion(Motion.quick, value: lines)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.accessibilityText)
    }
}
