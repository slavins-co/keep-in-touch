//
//  ManageStampRow.swift
//  KeepInTouch
//
//  A Paused or Snoozed row (P28): the person's 36 pt stamp, 14 pt, then the
//  name in New York with an optional status line ("until Dec 20") under it.
//  The stamp sits level with the name's first line; at accessibility sizes it
//  moves above the name (DESIGN.md Stamp spacing).
//

import SwiftUI

struct ManageStampRow: View {
    let person: Person
    var detail: String?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.showsNicknames) private var showsNicknames
    @ScaledMetric(relativeTo: .body) private var scaledStampWidth: CGFloat = StampSize.row.base

    var body: some View {
        SwiftUI.Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: StampSpacing.aboveNameAtAccessibilitySizes) {
                    stamp
                    text
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: StampSpacing.toTextInRows) {
                    stamp
                        .stampFirstLineGuide(capHeight: StampLayout.capHeight(
                            of: .title3, serif: true, weight: .semibold, at: dynamicTypeSize
                        ))
                    text
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(detail.map { "\(shownName), \($0)" } ?? shownName)
    }

    private var shownName: String { person.shownName(showsNicknames: showsNicknames) }

    private var stamp: some View {
        ContactStampView(
            cnIdentifier: person.cnIdentifier,
            displayName: person.displayName,
            avatarColor: person.avatarColor,
            width: StampSize.row.width(scaled: scaledStampWidth)
        )
        .accessibilityHidden(true)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(verbatim: shownName)
                .font(DS.Typography.rowName)
                .foregroundStyle(DS.Colors.primaryText)
            if let detail {
                Text(detail)
                    .font(DS.Typography.metadata)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        }
    }
}
