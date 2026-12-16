//
//  RecentGroupsSection.swift
//  KeepInTouch
//

import SwiftUI

/// Horizontally scrolling row of recent group selections shown at the
/// top of any picker while select mode is active. Tapping a chip fills
/// the selection in one tap — the seed for "persistent named groups"
/// down the road (#293 v2).
struct RecentGroupsSection: View {
    let groups: [RecentGroup]
    let peopleById: [UUID: Person]
    let onSelect: ([UUID]) -> Void

    var body: some View {
        if visibleGroups.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text("Recent")
                    .font(DS.Typography.sectionLabel)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .padding(.horizontal, DS.Spacing.lg)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.Spacing.md) {
                        ForEach(visibleGroups) { group in
                            chip(for: group)
                        }
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                }
            }
            .padding(.vertical, DS.Spacing.sm)
            .background(DS.Colors.secondaryBackground)
        }
    }

    /// Filter out any RecentGroup whose members no longer all exist —
    /// surfacing a chip that selects ghost UUIDs would just produce a
    /// silently shorter selection.
    private var visibleGroups: [RecentGroup] {
        groups.filter { group in
            !group.personIds.isEmpty &&
            group.personIds.allSatisfy { peopleById[$0] != nil }
        }
    }

    private func chip(for group: RecentGroup) -> some View {
        let members = group.personIds.compactMap { peopleById[$0] }
        let label = members.prefix(StampSpacing.maxChipStamps).map { firstName($0.displayName) }.joined(separator: ", ")
        let shown = StampSpacing.maxChipStamps
        let suffix = members.count > shown ? " +\(members.count - shown)" : ""

        return Button {
            onSelect(group.personIds)
            Haptics.medium()
        } label: {
            // DESIGN.md Stamp spacing, "Recent-group chip" (#450).
            HStack(spacing: StampSpacing.recentChipStampsToNames) {
                stamps(members: Array(members.prefix(StampSpacing.maxChipStamps)))
                Text("\(label)\(suffix)")
                    .font(DS.Typography.metadata)
                    .foregroundStyle(DS.Colors.primaryText)
                    .lineLimit(1)
            }
            .padding(.leading, StampSpacing.recentChipLeading)
            .padding(.trailing, StampSpacing.recentChipTrailing)
            .padding(.vertical, DS.Spacing.xs)
            .frame(minHeight: 44)
            .background(DS.Colors.pageBg)
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(DS.Colors.separator, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Recent group: \(members.map(\.displayName).joined(separator: ", "))")
        .accessibilityHint("Fills selection with this group")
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

    private func firstName(_ name: String) -> String {
        name.split(separator: " ").first.map(String.init) ?? name
    }
}
