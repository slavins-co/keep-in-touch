//
//  ContactCard.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

struct ContactCard: View {
    let person: Person
    let frequencyName: String
    let status: ContactStatus
    let daysOverdue: Int
    let timeAgo: String
    let lastMethod: TouchMethod?
    let groups: [Group]
    /// When non-nil, renders a leading select-mode checkmark in place of
    /// the chevron behavior. `nil` = not in select mode (default).
    var isSelected: Bool? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(alignment: .center, spacing: DS.Spacing.contactCardAvatarSpacing(scheme: colorScheme)) {
            if let isSelected {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(isSelected ? DS.Colors.heroAccentGreen : DS.Colors.muted)
                    .accessibilityHidden(true)
                    .transition(.scale.combined(with: .opacity))
            }

            ContactPhotoView(
                cnIdentifier: person.cnIdentifier,
                displayName: person.displayName,
                avatarColor: person.avatarColor,
                size: 48
            )

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                HStack(spacing: DS.Spacing.xs) {
                    nameText
                        .font(DS.Typography.contactCardName)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if person.birthday?.isToday == true {
                        Image(systemName: "gift.fill")
                            .font(.caption)
                            .foregroundStyle(Color.pink)
                    }
                }

                metadataRow
            }

            Spacer(minLength: DS.Spacing.xs)

            HStack(spacing: DS.Spacing.sm) {
                if let firstGroup = groups.first {
                    HStack(spacing: DS.Spacing.xs) {
                        Text(firstGroup.name.uppercased())
                            .font(DS.Typography.groupBadgeLabel)
                            .foregroundStyle(DS.Colors.groupBadgeText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(DS.Colors.groupBadgeBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                        if groups.count > 1 {
                            Text("+\(groups.count - 1)")
                                .font(DS.Typography.groupBadgeLabel)
                                .foregroundStyle(DS.Colors.groupBadgeText)
                        }
                    }
                }
                statusSymbol
            }
        }
        .padding(.vertical, DS.Spacing.contactCardVerticalPadding(scheme: colorScheme))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    // MARK: - Name

    private var nameText: Text {
        let base = Text(person.displayName)
            .foregroundStyle(DS.Colors.primaryText)
        if let nickname = person.displayNickname {
            let suffix = Text(" (\(nickname))")
                .foregroundStyle(Color(.secondaryLabel))
            return Text("\(base)\(suffix)")
        }
        return base
    }

    // MARK: - Metadata Row

    @ViewBuilder
    private var metadataRow: some View {
        if person.isPaused {
            Label("Paused", systemImage: "moon.fill")
                .font(DS.Typography.contactCardMeta)
                .foregroundStyle(Color(.tertiaryLabel))
        } else if person.isSnoozed() {
            Text("Snoozed \u{00B7} \(frequencyName)")
                .font(DS.Typography.contactCardMeta)
                .foregroundStyle(DS.Colors.textMuted)
        } else {
            Text("\(timeAgo) \u{00B7} \(frequencyName)")
                .font(DS.Typography.contactCardMeta)
                .foregroundStyle(Color(.secondaryLabel))
                .lineLimit(1)
        }
    }

    // MARK: - Status Symbol

    @ViewBuilder
    private var statusSymbol: some View {
        if person.isPaused {
            Image(systemName: "moon.fill")
                .font(.system(size: 12))
                .foregroundStyle(Color(.tertiaryLabel))
        } else if person.isSnoozed() {
            Image(systemName: "clock.fill")
                .font(.system(size: 12))
                .foregroundStyle(DS.Colors.textMuted)
        } else if person.customDueDate != nil {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 10))
                    .foregroundStyle(Color(.secondaryLabel))
                StatusIndicator(status: status, dotOnly: true)
            }
        } else {
            StatusIndicator(status: status, dotOnly: true)
        }
    }

    // MARK: - Accessibility

    private var accessibilityDescription: String {
        var parts: [String] = []
        if let isSelected {
            parts.append(isSelected ? "Selected" : "Not selected")
        }
        if let nickname = person.displayNickname {
            parts.append("Contact \(person.displayName), also known as \(nickname)")
        } else {
            parts.append("Contact \(person.displayName)")
        }

        if person.birthday?.isToday == true {
            parts.append("birthday today")
        }

        if person.isPaused {
            parts.append("paused")
        } else if person.isSnoozed() {
            parts.append("snoozed")
        } else {
            switch status {
            case .overdue:
                parts.append(daysOverdue > 0 ? "overdue by \(daysOverdue) days" : "overdue")
            case .dueSoon:
                parts.append("due soon")
            case .onTrack:
                parts.append("on track")
            case .unknown:
                parts.append("no contact yet")
            }

            if person.lastTouchAt == nil {
                // #395: timeAgo reads "Not logged yet" here; never voice "last contacted Not logged yet".
                if status != .unknown { parts.append("not logged yet") }
            } else if status != .unknown {
                parts.append("last contacted \(timeAgo)")
            }

            if let method = lastMethod {
                parts.append("via \(method.displayName)")
            }

            if person.customDueDate != nil {
                parts.append("has custom due date")
            }
        }

        parts.append("\(frequencyName) frequency")
        if !groups.isEmpty {
            let groupNames = groups.map(\.name).joined(separator: ", ")
            parts.append(groups.count == 1 ? "group \(groupNames)" : "groups \(groupNames)")
        }
        if isSelected == nil {
            parts.append("tap to view details")
        }

        return parts.joined(separator: ", ")
    }
}
