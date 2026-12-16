//
//  SelectedAvatarChips.swift
//  KeepInTouch
//

import SwiftUI

/// The selected people at the top of the bulk-log modal, each with a remove
/// badge so a mistake can be fixed without going back to the picker.
/// DESIGN.md Stamp spacing, "Bulk log sheet chip" (#450): a column 88-104 pt
/// wide, 10 pt of room above a 24 pt stamp for the badge on its top-trailing
/// corner, 6 pt, then the first name. At accessibility sizes the chips become
/// a list of full names, each with the same badge at the row's trailing edge.
struct SelectedAvatarChips: View {
    let people: [Person]
    let onRemove: (UUID) -> Void
    /// 24 pt in the app (Q6); the spacing sheet also draws 36 for comparison.
    var stampWidth: CGFloat = StampSize.chip.base

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let chipMinWidth: CGFloat = 88
    static let chipMaxWidth: CGFloat = 104
    static let badgeRoom: CGFloat = 10
    static let stampToName: CGFloat = 6
    static let chipSpacing: CGFloat = 8
    static let rowInset: CGFloat = 12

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
                    .padding(.vertical, DS.Spacing.sm)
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
            .stampRemoveBadge(fullName: person.displayName) {
                onRemove(person.id)
            }
            .padding(.top, Self.badgeRoom)

            Text(Self.firstName(person.displayName))
                .font(DS.Typography.meta)
                .foregroundStyle(DS.Colors.primaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .accessibilityHidden(true)
        }
        .frame(minWidth: Self.chipMinWidth, maxWidth: Self.chipMaxWidth)
    }

    private var nameList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(people) { person in
                HStack {
                    Text(person.displayName)
                        .font(DS.Typography.meta)
                        .foregroundStyle(DS.Colors.primaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityHidden(true)
                    StampRemoveBadge(fullName: person.displayName) {
                        onRemove(person.id)
                    }
                }
                .padding(.leading, Self.rowInset)
            }
        }
    }

    nonisolated static func firstName(_ name: String) -> String {
        name.split(separator: " ").first.map(String.init) ?? name
    }
}
