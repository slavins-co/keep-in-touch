//
//  ContactCard.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//
//  One contact row for Home and the Contacts tab (#405): stamp, name,
//  when they were last logged, and when they are due. Brick appears only
//  on the due text for past due, due today included (#446). From xxLarge text the row
//  stacks (stamp above the name block) so the name and due text wrap instead
//  of truncating. Below that, the due text keeps its full width beside or
//  under the name. The stamp follows DESIGN.md Stamp spacing (#450).
//

import SwiftUI

struct ContactCard: View {
    let person: Person
    let rowStatus: ContactRowStatus
    let groups: [Group]
    /// When non-nil, renders a leading select-mode checkmark (Contacts tab).
    /// `nil` = not in select mode (default).
    var isSelected: Bool? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var scaledStampWidth: CGFloat = StampSize.row.base

    private var stampWidth: CGFloat { StampSize.row.width(scaled: scaledStampWidth) }

    /// From xxLarge up the row stacks vertically, the stamp above the name
    /// block, so the name and due text get the full width. Side by side, the
    /// due text squeezed names to "J..." on narrow phones from xxLarge
    /// (#405 review).
    nonisolated static func usesStackedLayout(for size: DynamicTypeSize) -> Bool {
        size >= .xxLarge
    }

    var body: some View {
        // The select check centers on the stamp (DESIGN.md Select mode),
        // which sits at the name's first line, not on the whole row.
        HStack(alignment: .stampCenter, spacing: StampSpacing.checkToStamp) {
            if let isSelected {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? DS.Colors.ink : DS.Colors.secondaryText)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }

            if Self.usesStackedLayout(for: dynamicTypeSize) {
                VStack(alignment: .leading, spacing: StampSpacing.aboveNameAtAccessibilitySizes) {
                    stamp
                        .alignmentGuide(.stampCenter) { $0[VerticalAlignment.center] }
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        nameLine
                        lastLoggedLine
                        dueLine
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: StampSpacing.toTextInRows) {
                    stamp
                        .stampFirstLineGuide(capHeight: nameCapHeight)
                        .alignmentGuide(.stampCenter) { $0[VerticalAlignment.center] }

                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        // The due text is never squeezed: it shares the name's
                        // line when both fit whole, and drops below it otherwise.
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                                nameLine
                                Spacer(minLength: 0)
                                dueLine
                            }
                            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                                nameLine
                                dueLine
                            }
                        }
                        lastLoggedLine
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.vertical, DS.Spacing.contactCardVerticalPadding(scheme: colorScheme))
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityLabel(
            name: person.displayName,
            nickname: person.displayNickname,
            isSelected: isSelected,
            birthdayToday: isBirthdayToday,
            rowStatus: rowStatus,
            groupNames: groups.map(\.name)
        ))
    }

    private var stamp: some View {
        ContactStampView(
            cnIdentifier: person.cnIdentifier,
            displayName: person.displayName,
            avatarColor: person.avatarColor,
            width: stampWidth
        )
    }

    /// Cap height of `DS.Typography.rowName` (New York title3 semibold) at
    /// the current text size: the stamp's top sits level with it.
    private var nameCapHeight: CGFloat {
        StampLayout.capHeight(of: .title3, serif: true, weight: .semibold, at: dynamicTypeSize)
    }

    private var isBirthdayToday: Bool {
        person.birthday?.isToday == true
    }

    // MARK: - Lines

    private var nameLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            nameText
                .font(DS.Typography.rowName)
                .lineLimit(Self.usesStackedLayout(for: dynamicTypeSize) ? nil : 2)
            if isBirthdayToday {
                Image(systemName: Symbols.gift)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .accessibilityLabel("Birthday today")
            }
        }
    }

    private var nameText: Text {
        let name = Text(person.displayName).foregroundStyle(DS.Colors.primaryText)
        guard let nickname = person.displayNickname else { return name }
        return Text("\(name) \(Text("(\(nickname))").foregroundStyle(DS.Colors.secondaryText))")
    }

    private var lastLoggedLine: some View {
        Text(secondaryText)
            .font(DS.Typography.meta)
            .foregroundStyle(DS.Colors.secondaryText)
            .lineLimit(Self.usesStackedLayout(for: dynamicTypeSize) ? nil : 2)
    }

    /// "Last in touch 3 weeks ago", plus group names as plain text.
    private var secondaryText: String {
        guard !groups.isEmpty else { return rowStatus.lastLoggedText }
        return ([rowStatus.lastLoggedText] + groups.map(\.name)).joined(separator: ", ")
    }

    @ViewBuilder
    private var dueLine: some View {
        if let dueText = rowStatus.dueText {
            Text(dueText)
                .font(DS.Typography.meta)
                .foregroundStyle(dueColor)
        }
    }

    /// Brick only on past-due lines (due today included, Q5). Due soon
    /// keeps its emphasis flag but reads in `secondaryText` (I27 allows
    /// dropping it from due soon; DESIGN.md: no orange).
    private var dueColor: Color {
        switch rowStatus.emphasis {
        case .overdue: return DS.Colors.pastDue
        case .dueSoon, .none: return DS.Colors.secondaryText
        }
    }

    // MARK: - Accessibility

    /// One combined VoiceOver label: "Sample Person, last in touch 3 weeks
    /// ago, due in 2 days". A past-due row keeps the section's words
    /// ("reach out, 3 days past due"), which the visible row drops. The tap hint lives on the call site's Button.
    nonisolated static func accessibilityLabel(
        name: String,
        nickname: String?,
        isSelected: Bool?,
        birthdayToday: Bool,
        rowStatus: ContactRowStatus,
        groupNames: [String]
    ) -> String {
        var parts: [String] = []
        if let isSelected {
            parts.append(isSelected ? "Selected" : "Not selected")
        }
        parts.append(name)
        if let nickname {
            parts.append("also known as \(nickname)")
        }
        if birthdayToday {
            parts.append("birthday today")
        }
        parts.append(rowStatus.lastLoggedText.lowercasedFirstLetter)
        if let dueText = rowStatus.dueText {
            if rowStatus.emphasis == .overdue {
                parts.append("reach out")
            }
            parts.append(dueText.lowercasedFirstLetter)
        }
        if !groupNames.isEmpty {
            let joined = groupNames.joined(separator: ", ")
            parts.append(groupNames.count == 1 ? "group \(joined)" : "groups \(joined)")
        }
        return parts.joined(separator: ", ")
    }
}

private extension String {
    var lowercasedFirstLetter: String {
        prefix(1).lowercased() + dropFirst()
    }
}
