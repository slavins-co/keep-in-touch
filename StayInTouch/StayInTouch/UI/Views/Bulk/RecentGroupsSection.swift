//
//  RecentGroupsSection.swift
//  KeepInTouch
//
//  "Recent" at the top of Home and Contacts in select mode (P12, #457):
//  the label in the section-label style, then chips that each select a
//  past batch in one tap. A chip is a 44 pt capsule with a hairline, up to
//  three 24 pt stamps and the first names (DESIGN.md Stamp spacing). The
//  chips scroll sideways from the 24 pt edge; at accessibility sizes they
//  stack as lines whose names wrap. Chips select people, so no remove badge.
//

import SwiftUI

struct RecentGroupsSection: View {
    let groups: [RecentGroup]
    let peopleById: [UUID: Person]
    let onSelect: ([UUID]) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.showsNicknames) private var showsNicknames

    /// The page margin (DESIGN.md Layout).
    private static let edge: CGFloat = DS.Spacing.xxl

    var body: some View {
        if visibleGroups.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text("Recent")
                    .font(DS.Typography.sectionLabel)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, Self.edge)

                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        chips
                    }
                    .padding(.horizontal, Self.edge)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DS.Spacing.sm) {
                            chips
                        }
                        .padding(.horizontal, Self.edge)
                    }
                }
            }
            .padding(.top, DS.Spacing.sm)
            .padding(.bottom, DS.Spacing.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.Colors.paper)
        }
    }

    // MARK: - Words

    /// "Kate, Maximiliana, Mom", then "+2" for anyone past the three stamps.
    /// Takes short names (`Person.shortName(showsNicknames:)`), so the
    /// "Show nicknames" setting is applied by the caller.
    nonisolated static func chipNames(_ shortNames: [String]) -> String {
        let shown = shortNames.prefix(StampSpacing.maxChipStamps).joined(separator: ", ")
        let rest = shortNames.count - StampSpacing.maxChipStamps
        return rest > 0 ? "\(shown) +\(rest)" : shown
    }

    /// VoiceOver reads every full name: "Select Kate Bell, Mom".
    nonisolated static func chipAccessibilityLabel(_ displayNames: [String]) -> String {
        "Select \(displayNames.joined(separator: ", "))"
    }

    // MARK: - Chips

    /// Filter out any RecentGroup whose members no longer all exist —
    /// surfacing a chip that selects ghost UUIDs would just produce a
    /// silently shorter selection.
    private var visibleGroups: [RecentGroup] {
        groups.filter { group in
            !group.personIds.isEmpty &&
            group.personIds.allSatisfy { peopleById[$0] != nil }
        }
    }

    private var chips: some View {
        ForEach(visibleGroups) { group in
            chip(for: group)
        }
    }

    private func chip(for group: RecentGroup) -> some View {
        let members = group.personIds.compactMap { peopleById[$0] }
        let names = members.map { $0.shownName(showsNicknames: showsNicknames) }
        let shortNames = members.map { $0.shortName(showsNicknames: showsNicknames) }
        let isStacked = dynamicTypeSize.isAccessibilitySize

        return Button {
            onSelect(group.personIds)
            Haptics.medium()
        } label: {
            // DESIGN.md Stamp spacing, "Recent-group chip" (#450).
            HStack(spacing: StampSpacing.recentChipStampsToNames) {
                stamps(members: Array(members.prefix(StampSpacing.maxChipStamps)))
                Text(Self.chipNames(shortNames))
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.primaryText)
                    .multilineTextAlignment(.leading)
                    // One line while the chips scroll sideways; the names
                    // wrap once they stack at accessibility sizes.
                    .fixedSize(horizontal: !isStacked, vertical: true)
            }
            .padding(.leading, StampSpacing.recentChipLeading)
            .padding(.trailing, StampSpacing.recentChipTrailing)
            .padding(.vertical, DS.Spacing.xs)
            .frame(minHeight: DS.Spacing.tapTarget)
            .overlay(Capsule().strokeBorder(DS.Colors.separator, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.chipAccessibilityLabel(names))
        .accessibilityHint("Replaces the selection with these people")
    }

    /// Up to three 24 pt stamps, 6 pt apart, never overlapping.
    private func stamps(members: [Person]) -> some View {
        HStack(spacing: StampSpacing.betweenChipStamps) {
            ForEach(members) { person in
                ContactStampView(
                    cnIdentifier: person.cnIdentifier,
                    displayName: person.displayName,
                    avatarColor: person.avatarColor,
                    width: StampSize.chip.base
                )
            }
        }
    }
}
