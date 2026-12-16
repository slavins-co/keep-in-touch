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
                .font(DS.Typography.personName)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let nickname = viewModel.person.displayNickname {
                Text("\u{2018}\(nickname)\u{2019}")
                    .font(DS.Typography.contactCardMeta)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityLabel("Nickname \(nickname)")
            }

            PersonHeroStatusView(lines: statusLines)

            if let cadenceName = viewModel.cadence?.name {
                Text(cadenceName)
                    .font(DS.Typography.contactCardMeta)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .accessibilityLabel("Frequency \(cadenceName)")
            }

            if let birthday = viewModel.displayBirthday {
                Button(action: onBirthdayEdit) {
                    Label("Birthday \(birthday.formatted)", systemImage: Symbols.gift)
                        .font(DS.Typography.contactCardMeta)
                        .foregroundStyle(DS.Colors.secondaryText)
                        .frame(minHeight: DS.Spacing.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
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
                            .monospacedDigit()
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
                    .foregroundStyle(DS.Colors.secondaryText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text("Contact unavailable")
                        .font(DS.Typography.metadata.weight(.semibold))
                        .foregroundStyle(DS.Colors.primaryText)
                    Text("This contact may have been deleted or merged.")
                        .font(DS.Typography.caption)
                        .foregroundStyle(DS.Colors.secondaryText)
                }
            }

            // Action row — horizontal, 44pt min targets
            HStack(spacing: DS.Spacing.lg) {
                Button {
                    onLinkContact()
                } label: {
                    Text("Link to Contact")
                        .font(DS.Typography.caption.weight(.semibold))
                        .foregroundStyle(DS.Colors.ink)
                        .padding(.horizontal, DS.Spacing.md)
                        .frame(minHeight: DS.Spacing.tapTarget)
                        .background(DS.Colors.paper)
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
                        .foregroundStyle(DS.Colors.ink)
                        .frame(minHeight: DS.Spacing.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }
        .padding(DS.Spacing.md)
        .background(Color(.tertiarySystemFill))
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
                .foregroundStyle(DS.Colors.onInk)
        }
        .padding(DS.Spacing.md)
        .background(Color(.tertiarySystemFill))
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .padding(.bottom, DS.Spacing.md)
    }

    // MARK: - Computed Properties

    private var personGroups: [Group] {
        viewModel.groups.filter { viewModel.person.groupIds.contains($0.id) }
    }

    private var statusLines: StatusLines {
        Self.statusLines(for: viewModel.person, cadence: viewModel.cadence, referenceDate: Date())
    }

    // MARK: - Status lines (#407)

    /// The hero's two status lines: when you last talked and when you are
    /// next due. Only an overdue line carries color.
    struct StatusLines: Equatable {
        /// "Last talked 3 weeks ago", or "Not logged yet".
        let lastTalked: String
        /// "Next due Jan 13", "Due today", "Overdue by 4 days", "Paused",
        /// "Snoozed until Jan 13", or nil when no due date can be derived.
        let nextDue: String?
        let isOverdue: Bool

        var accessibilityText: String {
            [lastTalked, nextDue].compactMap { $0 }.joined(separator: ". ")
        }
    }

    /// Pure so it can be unit tested. A person with no logged touch reads
    /// "Not logged yet" and never "All good" (#395).
    nonisolated static func statusLines(for person: Person, cadence: Cadence?, referenceDate: Date) -> StatusLines {
        let calculator = FrequencyCalculator(referenceDate: referenceDate)
        let lastTalked = person.lastTouchAt.map {
            "Last talked \(relativeDayText(from: $0, to: referenceDate, calculator: calculator))"
        } ?? "Not logged yet"

        if person.isPaused {
            return StatusLines(lastTalked: lastTalked, nextDue: "Paused", isOverdue: false)
        }
        if person.isSnoozed(at: referenceDate), let snoozedUntil = person.snoozedUntil {
            let until = shortDate(snoozedUntil, referenceDate: referenceDate)
            return StatusLines(lastTalked: lastTalked, nextDue: "Snoozed until \(until)", isOverdue: false)
        }

        // Keyed by the person's own cadence id: the view model fetched
        // `cadence` for exactly that id.
        guard let cadence else {
            return StatusLines(lastTalked: lastTalked, nextDue: nil, isOverdue: false)
        }
        let byId = [person.cadenceId: cadence]
        guard let due = calculator.effectiveDueDate(for: person, cadencesById: byId) else {
            return StatusLines(lastTalked: lastTalked, nextDue: nil, isOverdue: false)
        }

        if calculator.status(for: person, cadencesById: byId) == .overdue {
            let days = calculator.daysOverdue(for: person, cadencesById: byId)
            let text = days == 0 ? "Due today" : "Overdue by \(days) day\(days == 1 ? "" : "s")"
            return StatusLines(lastTalked: lastTalked, nextDue: text, isOverdue: true)
        }
        return StatusLines(
            lastTalked: lastTalked,
            nextDue: "Next due \(shortDate(due, referenceDate: referenceDate))",
            isOverdue: false
        )
    }

    /// "today", "yesterday", "5 days ago", "3 weeks ago", "4 months ago",
    /// "2 years ago". Calendar-day based so it rolls over at midnight.
    nonisolated private static func relativeDayText(from date: Date, to referenceDate: Date, calculator: FrequencyCalculator) -> String {
        let days = max(0, calculator.calendarDaysBetween(from: date, to: referenceDate))
        switch days {
        case 0: return "today"
        case 1: return "yesterday"
        case 2..<14: return "\(days) days ago"
        case 14..<60: return "\(days / 7) weeks ago"
        default:
            let calendar = Calendar.current
            let months = calendar.dateComponents(
                [.month], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: referenceDate)
            ).month ?? 0
            if months < 12 { return "\(max(2, months)) months ago" }
            let years = months / 12
            return years == 1 ? "a year ago" : "\(years) years ago"
        }
    }

    /// "Jan 13", with the year added when it is not the reference year.
    nonisolated private static func shortDate(_ date: Date, referenceDate: Date) -> String {
        let cal = Calendar.current
        let style = Date.FormatStyle().month(.abbreviated).day()
        if cal.component(.year, from: date) == cal.component(.year, from: referenceDate) {
            return date.formatted(style)
        }
        return date.formatted(style.year())
    }
}
