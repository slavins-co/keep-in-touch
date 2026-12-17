//
//  HomeHeadlineBlock.swift
//  KeepInTouch
//
//  The first thing on Home (P9, #456): the New York headline that answers
//  "whose turn is it?", then the subline in secondary text. Caught up uses
//  the same block ("All caught up." / "No one needs a nudge today.";
//  replaces AllCaughtUpView). At accessibility sizes the subline is dropped
//  so the first row stays on screen.
//

import SwiftUI

struct HomeHeadlineBlock: View {
    let headline: String
    let subline: String?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(headline)
                .font(DS.Typography.homeHeadline)
                .foregroundStyle(DS.Colors.primaryText)
                .monospacedDigit()
                // The count changes in place after a log (P38, rule 7).
                .contentTransition(.numericText())
                .fixedSize(horizontal: false, vertical: true)
            if let subline, !dynamicTypeSize.isAccessibilitySize {
                Text(subline)
                    .font(DS.Typography.body)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
