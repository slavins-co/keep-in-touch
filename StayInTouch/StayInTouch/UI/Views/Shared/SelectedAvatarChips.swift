//
//  SelectedAvatarChips.swift
//  KeepInTouch
//

import SwiftUI

/// The selected people at the top of the bulk-log modal, each with a remove
/// badge so a mistake can be fixed without going back to the picker.
/// DESIGN.md Stamp spacing, "Bulk log sheet chip" (#450): a column 88-104 pt
/// wide, 10 pt of room above a 36 pt stamp for the badge on its top-trailing
/// corner, 6 pt, then the short name (nickname or first name). At accessibility sizes the chips become
/// a list of shown names, each with the same badge at the row's trailing edge.
struct SelectedAvatarChips: View {
    let people: [Person]
    let onRemove: (UUID) -> Void
    /// 36 pt (signed off 2026-12-16); the spacing sheet also draws 24 for comparison.
    var stampWidth: CGFloat = StampSize.bulkChip.base

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.showsNicknames) private var showsNicknames

    static let chipMinWidth: CGFloat = 88
    static let chipMaxWidth: CGFloat = 104
    static let badgeRoom: CGFloat = 10
    static let stampToName: CGFloat = 6
    static let chipSpacing: CGFloat = 8
    static let rowInset: CGFloat = 12
    /// At accessibility sizes the name list scrolls past this height.
    static let nameListMaxHeight: CGFloat = 220

    var body: some View {
        SwiftUI.Group {
            if dynamicTypeSize.isAccessibilitySize {
                nameList
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Self.chipSpacing) {
                        ForEach(people) { person in
                            chip(for: person)
                        }
                    }
                    .padding(.horizontal, Self.rowInset)
                    // 12 pt above the 10 pt badge room keeps the whole 44 pt
                    // badge target inside the scroller's bounds.
                    .padding(.vertical, Self.rowInset)
                }
            }
        }
        .background(DS.Colors.secondaryGroupedBackground)
    }

    private func chip(for person: Person) -> some View {
        VStack(spacing: Self.stampToName) {
            ContactStampView(
                cnIdentifier: person.cnIdentifier,
                displayName: person.displayName,
                avatarColor: person.avatarColor,
                width: stampWidth
            )
            .stampRemoveBadge(fullName: person.shownName(showsNicknames: showsNicknames)) {
                onRemove(person.id)
            }
            .padding(.top, Self.badgeRoom)

            Text(person.shortName(showsNicknames: showsNicknames))
                .font(DS.Typography.meta)
                .foregroundStyle(DS.Colors.primaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .accessibilityHidden(true)
        }
        // The ideal width matters here: a horizontal ScrollView proposes no
        // width, so without it the name never wraps to its second line.
        .frame(minWidth: Self.chipMinWidth, idealWidth: Self.chipMaxWidth, maxWidth: Self.chipMaxWidth)
    }

    /// Full names, each with its remove badge. Past a capped height the list
    /// scrolls, so a large batch never pushes the log form off the sheet.
    private var nameList: some View {
        ViewThatFits(in: .vertical) {
            nameRows
            ScrollView { nameRows }
                .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxHeight: Self.nameListMaxHeight)
    }

    private var nameRows: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            ForEach(people) { person in
                HStack(alignment: .top) {
                    Text(person.shownName(showsNicknames: showsNicknames))
                        .font(DS.Typography.meta)
                        .foregroundStyle(DS.Colors.primaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityHidden(true)
                    StampRemoveBadge(fullName: person.shownName(showsNicknames: showsNicknames)) {
                        onRemove(person.id)
                    }
                }
                .padding(.leading, Self.rowInset)
            }
        }
    }
}
