//
//  RegisterRow.swift
//  KeepInTouch
//
//  One register row for Home and the Contacts tab (P10, #455; replaces
//  ContactCard): the stamp, the name block (shown name, status
//  line, and the groups line while searching or filtering by group), then
//  the days column on the trailing edge, on the name's first baseline.
//  Brick only on past-due status lines, due today included (Q5). At
//  accessibility sizes the row stacks and the days column becomes a line.
//  Layout and spacing: DESIGN.md Layout (Register) and Stamp spacing.
//

import SwiftUI

struct RegisterRow: View {
    let person: Person
    let rowStatus: ContactRowStatus
    let groups: [Group]
    /// Shows the groups line under the status. Home turns it on while
    /// searching or filtering by group, so a match by group shows why (Q2).
    var showsGroups: Bool = false
    /// When non-nil, renders the leading select-mode check (P12): an ink
    /// `checkmark.circle.fill` when selected, an outline circle in
    /// `secondaryText` when not. `nil` = not in select mode (default).
    var isSelected: Bool? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.showsNicknames) private var showsNicknames
    @ScaledMetric(relativeTo: .body) private var scaledStampWidth: CGFloat = StampSize.row.base

    private var stampWidth: CGFloat { StampSize.row.width(scaled: scaledStampWidth) }

    /// At accessibility sizes the row stacks: stamp, name block, then the
    /// days as a line, so names wrap instead of truncating.
    nonisolated static func usesStackedLayout(for size: DynamicTypeSize) -> Bool {
        size.isAccessibilitySize
    }

    private var isStacked: Bool { Self.usesStackedLayout(for: dynamicTypeSize) }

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

            if isStacked {
                VStack(alignment: .leading, spacing: StampSpacing.aboveNameAtAccessibilitySizes) {
                    stamp
                        .alignmentGuide(.stampCenter) { $0[VerticalAlignment.center] }
                    nameBlock
                        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                    Text(rowStatus.daysSinceLastTouchText)
                        .font(DS.Typography.meta)
                        .contentTransition(.numericText())
                        .foregroundStyle(DS.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: StampSpacing.toTextInRows) {
                    stamp
                        .stampFirstLineGuide(capHeight: nameCapHeight)
                        .alignmentGuide(.stampCenter) { $0[VerticalAlignment.center] }

                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                        nameBlock
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                        daysColumn
                    }
                }
            }
        }
        .padding(.vertical, DS.Spacing.sm)
        .frame(minHeight: DS.Spacing.tapTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityLabel(
            name: person.shownName(showsNicknames: showsNicknames),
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

    // MARK: - Name block

    private var nameBlock: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            nameLine
            if let dueText = rowStatus.dueText {
                // Wraps rather than truncating, as the name does: beside the
                // select check at AX 5 it ran out of width (#513).
                Text(dueText)
                    .font(DS.Typography.meta)
                    .foregroundStyle(dueColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showsGroups, !groups.isEmpty {
                metaLine(groups.map(\.name).joined(separator: ", "))
            }
        }
    }

    private var nameLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            Text(person.shownName(showsNicknames: showsNicknames))
                .font(DS.Typography.rowName)
                .foregroundStyle(DS.Colors.primaryText)
                .lineLimit(isStacked ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
            if isBirthdayToday {
                Image(systemName: Symbols.gift)
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        }
    }

    private func metaLine(_ text: String) -> some View {
        Text(text)
            .font(DS.Typography.meta)
            .foregroundStyle(DS.Colors.secondaryText)
            .lineLimit(isStacked ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Brick only on past-due lines (due today included, Q5). Due soon
    /// keeps its emphasis flag but reads in `secondaryText` (no orange).
    private var dueColor: Color {
        switch rowStatus.emphasis {
        case .overdue: return DS.Colors.pastDue
        case .dueSoon, .none: return DS.Colors.secondaryText
        }
    }

    /// Calendar days since the last logged touch (I27), "–" when nothing is
    /// logged; the number in `secondaryText` regular so the brick status
    /// leads (Q7).
    private var daysColumn: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(rowStatus.daysColumnText)
                .font(DS.Typography.daysNumber)
                // Changes in place after a log (P38, motion.md rule 7).
                .contentTransition(.numericText())
            Text("days")
                .font(DS.Typography.daysLabel)
        }
        .foregroundStyle(DS.Colors.secondaryText)
        .fixedSize()
    }

    // MARK: - Accessibility

    /// One combined VoiceOver label: "Sample Person, last in touch 3 weeks
    /// ago, due in 2 days". A past-due row keeps the section's words
    /// ("reach out, 3 days past due"), which the visible row drops. The tap
    /// hint lives on the call site's Button. In select mode the selection is
    /// the `.isSelected` trait, not words (`selectModeAccessibility`).
    nonisolated static func accessibilityLabel(
        name: String,
        birthdayToday: Bool,
        rowStatus: ContactRowStatus,
        groupNames: [String]
    ) -> String {
        var parts: [String] = [name]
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

    /// The select-mode hint says what a tap does to this row's selection.
    nonisolated static func selectHint(isSelected: Bool) -> String {
        isSelected ? "Removes from the selection" : "Adds to the selection"
    }
}

extension View {
    /// A register row's button in select mode: the `.isSelected` trait on
    /// selected rows and an outcome hint. Outside select mode, the hint
    /// says the tap opens the person.
    func selectModeAccessibility(isSelecting: Bool, isSelected: Bool) -> some View {
        self
            .accessibilityAddTraits(isSelecting && isSelected ? .isSelected : [])
            .accessibilityHint(isSelecting
                               ? RegisterRow.selectHint(isSelected: isSelected)
                               : "Opens contact details")
    }
}

private extension String {
    var lowercasedFirstLetter: String {
        prefix(1).lowercased() + dropFirst()
    }
}
