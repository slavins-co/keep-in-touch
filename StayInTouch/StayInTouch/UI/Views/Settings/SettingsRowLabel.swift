//
//  SettingsRowLabel.swift
//  KeepInTouch
//
//  A Settings row's title and glyph (P34): the glyph in `secondaryText` in a
//  fixed 28 pt column, so every title shares one leading edge. At
//  accessibility sizes the column hides and the title keeps the row's full
//  width. A one-word title still wider than the row ("Notifications" at
//  AX 5) shrinks to fit on one line instead of breaking mid-word (#513);
//  longer titles wrap between words.
//

import SwiftUI

struct SettingsRowLabel: View {
    nonisolated static let iconColumnWidth: CGFloat = 28
    /// The section-label rule (DESIGN.md Type): shrink, never hyphenate.
    nonisolated static let accessibilityMinimumScale: CGFloat = 0.75

    /// Only a one-word title shrinks: it can't break anywhere but mid-word.
    /// A title with spaces wraps between its words, as before.
    nonisolated static func shrinksToOneLine(_ title: String) -> Bool {
        !title.contains(where: \.isWhitespace)
    }

    let title: String
    let systemImage: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            if Self.shrinksToOneLine(title) {
                Text(title)
                    .foregroundStyle(DS.Colors.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(Self.accessibilityMinimumScale)
            } else {
                Text(title)
                    .foregroundStyle(DS.Colors.primaryText)
            }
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

/// A group's name in `text` after a small dot in its color (P28). The dot is
/// decorative; the name carries the group.
struct GroupNameLabel: View {
    let name: String
    let colorHex: String

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            Circle()
                .fill(Color(hex: colorHex))
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(verbatim: name)
                .foregroundStyle(DS.Colors.primaryText)
        }
    }
}
