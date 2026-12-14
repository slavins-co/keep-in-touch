//
//  PersonHeroSection.swift
//  KeepInTouch
//

import SwiftUI

struct PersonHeroSection: View {
    @ObservedObject var viewModel: PersonDetailViewModel
    var onBirthdayEdit: () -> Void
    var onResumePrompt: () -> Void
    var onRemoveConfirm: () -> Void
    var onLinkContact: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.bottom, DS.Spacing.lg)

            if viewModel.person.contactUnavailable {
                unavailableContactBanner
            }

            if viewModel.person.isPaused {
                pausedBanner
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .center, spacing: DS.Spacing.sm) {
            ContactPhotoView(
                cnIdentifier: viewModel.person.cnIdentifier,
                displayName: viewModel.person.displayName,
                avatarColor: viewModel.person.avatarColor,
                size: 96
            )
            .overlay(Circle().stroke(DS.Colors.heroAvatarRing, lineWidth: 4))
            .shadow(color: .black.opacity(0.10), radius: 8, y: 6)

            Text(viewModel.person.displayName)
                .font(DS.Typography.sheetHeroName)
                .lineLimit(2)
                .multilineTextAlignment(.center)

            if let nickname = viewModel.person.displayNickname {
                Text("\u{2018}\(nickname)\u{2019}")
                    .font(DS.Typography.contactCardMeta)
                    .foregroundStyle(Color(.secondaryLabel))
                    .multilineTextAlignment(.center)
                    .accessibilityLabel("Nickname \(nickname)")
            }

            Text(statusLabel())
                .font(DS.Typography.detailStatusLine)
                .foregroundStyle(statusLineColor)
                .multilineTextAlignment(.center)

            if let birthday = viewModel.displayBirthday {
                Button {
                    onBirthdayEdit()
                } label: {
                    HStack(spacing: DS.Spacing.xs) {
                        Image(systemName: "gift.fill")
                            .font(.caption)
                        Text(birthday.formatted)
                            .font(DS.Typography.contactCardMeta)
                    }
                    .foregroundStyle(Color(.secondaryLabel))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Birthday \(birthday.formatted)")
                .accessibilityHint("Opens birthday editor")
            }

            if !personGroups.isEmpty {
                HStack(spacing: DS.Spacing.sm) {
                    ForEach(personGroups.prefix(3), id: \.id) { group in
                        GroupPill(group: group)
                    }
                    if personGroups.count > 3 {
                        Text("+\(personGroups.count - 3)")
                            .font(DS.Typography.caption)
                            .foregroundStyle(DS.Colors.secondaryText)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Banners

    private var unavailableContactBanner: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            // Info row
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text("Contact unavailable")
                        .font(DS.Typography.metadata.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("This contact may have been deleted or merged.")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }

            // Action row — horizontal, 44pt min targets
            HStack(spacing: DS.Spacing.lg) {
                Button {
                    onLinkContact()
                } label: {
                    Text("Link to Contact")
                        .font(DS.Typography.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, DS.Spacing.md)
                        .frame(minHeight: DS.Spacing.tapTarget)
                        .background(.white.opacity(0.3))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Link to a contact")
                .accessibilityHint("Opens contact picker to reconnect this person")

                Button {
                    onRemoveConfirm()
                } label: {
                    Text("Remove")
                        .font(DS.Typography.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(minHeight: DS.Spacing.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }
        .padding(DS.Spacing.md)
        .background(DS.Colors.statusDueSoon)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .padding(.bottom, DS.Spacing.md)
    }

    private var pausedBanner: some View {
        HStack {
            Text("Tracking paused")
                .font(DS.Typography.metadata)
            Spacer()
            Button("Resume") { onResumePrompt() }
                .buttonStyle(.borderedProminent)
        }
        .padding(DS.Spacing.md)
        .background(DS.Colors.statusUnknown.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .padding(.bottom, DS.Spacing.md)
    }

    // MARK: - Computed Properties

    private var personGroups: [Group] {
        viewModel.groups.filter { viewModel.person.groupIds.contains($0.id) }
    }

    private func statusLabel() -> String {
        Self.statusLabel(for: viewModel.person, cadence: viewModel.cadence, referenceDate: Date())
    }

    /// Hero status line. Pure so it can be unit tested. A person with no
    /// logged touch never reads "All good" (#395): they get "Not logged yet"
    /// plus the due date derived from the cadence start.
    static func statusLabel(for person: Person, cadence: Cadence?, referenceDate: Date) -> String {
        let cadenceName = cadence?.name ?? "Frequency"
        let calculator = FrequencyCalculator(referenceDate: referenceDate)
        let status: ContactStatus = cadence.map { calculator.status(for: person, in: [$0]) } ?? .onTrack

        if person.isPaused {
            return "\(cadenceName) \u{00B7} Paused"
        }

        if person.isSnoozed(at: referenceDate), let snoozedUntil = person.snoozedUntil {
            let formatted = dueDateFormatter.string(from: snoozedUntil)
            return "\(cadenceName) \u{00B7} Snoozed until \(formatted)"
        }

        if person.lastTouchAt == nil, status != .overdue {
            if let cadence, let due = calculator.effectiveDueDate(for: person, in: [cadence]) {
                return "\(cadenceName) \u{00B7} Not logged yet \u{00B7} Due \(dueDateFormatter.string(from: due))"
            }
            return "\(cadenceName) \u{00B7} Not logged yet"
        }

        switch status {
        case .onTrack:
            return "\(cadenceName) \u{00B7} All good"
        case .dueSoon:
            let days = max(0, cadence.flatMap { calculator.daysUntilDue(for: person, in: [$0]) } ?? 0)
            return days > 0 ? "\(cadenceName) \u{00B7} Due in \(days)d" : "\(cadenceName) \u{00B7} Check in soon"
        case .overdue:
            let days = cadence.map { calculator.daysOverdue(for: person, in: [$0]) } ?? 0
            if days >= 14 {
                let weeks = days / 7
                return "\(cadenceName) \u{00B7} Overdue by \(weeks) week\(weeks == 1 ? "" : "s")"
            }
            return "\(cadenceName) \u{00B7} Overdue by \(days) day\(days == 1 ? "" : "s")"
        case .unknown:
            return "\(cadenceName) \u{00B7} Not logged yet"
        }
    }

    private var currentStatus: ContactStatus {
        guard let cadence = viewModel.cadence else { return .onTrack }
        return FrequencyCalculator().status(for: viewModel.person, in: [cadence])
    }

    private var statusLineColor: Color {
        if viewModel.person.isPaused {
            return DS.Colors.textMuted
        }
        if viewModel.person.isSnoozed() {
            return DS.Colors.textMuted
        }
        // #395: the label says "Not logged yet", so don't paint it the "All good" color.
        if viewModel.person.lastTouchAt == nil, currentStatus == .onTrack {
            return DS.Colors.statusColor(for: .unknown)
        }
        return DS.Colors.statusColor(for: currentStatus)
    }

    private static let dueDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f
    }()
}
