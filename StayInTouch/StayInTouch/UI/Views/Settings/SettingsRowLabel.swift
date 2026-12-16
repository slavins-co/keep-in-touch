//
//  SettingsRowLabel.swift
//  KeepInTouch
//
//  A Settings row's title and glyph (P34): the glyph in `secondaryText` in a
//  fixed 28 pt column, so every title shares one leading edge. At
//  accessibility sizes the column hides and the title keeps the row's full
//  width instead of breaking mid-word.
//

import SwiftUI

struct SettingsRowLabel: View {
    nonisolated static let iconColumnWidth: CGFloat = 28

    let title: String
    let systemImage: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Text(title)
                .foregroundStyle(DS.Colors.primaryText)
        } else {
            Label {
                Text(title)
                    .foregroundStyle(DS.Colors.primaryText)
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .frame(width: Self.iconColumnWidth)
                    .accessibilityHidden(true)
            }
        }
    }
}
