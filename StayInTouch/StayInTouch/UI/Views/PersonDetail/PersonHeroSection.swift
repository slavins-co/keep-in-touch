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

    /// DESIGN.md Stamp sizes: 64 at Large, scaled with `.title`, cap 96.
    @ScaledMetric(relativeTo: .title) private var scaledStampWidth: CGFloat = StampSize.detail.base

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
            CancelledStampView(
                cnIdentifier: viewModel.person.cnIdentifier,
                displayName: viewModel.person.displayName,
                avatarColor: viewModel.person.avatarColor,
                width: StampSize.detail.width(scaled: scaledStampWidth),
                postmark: viewModel.postmark
            )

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
                Image(systemName: Symbols.warning)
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
                .onInkProminentLabel()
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

    /// The hero's two status lines: when you were last in touch, and how,
    /// and when you are next due. Only a past-due line carries color.
    struct StatusLines: Equatable {
        /// "Last in touch 3 weeks ago, by text", or "Not logged yet".
        let lastInTouch: String
        /// "Next due Jan 13", "Due today", "4 days past due", "Paused",
        /// "Snoozed until Jan 13", or nil when no due date can be derived.
        let nextDue: String?
        let isOverdue: Bool

        var accessibilityText: String {
            [lastInTouch, nextDue].compactMap { $0 }.joined(separator: ". ")
        }
    }

    /// Pure so it can be unit tested. A person with no logged touch reads
    /// "Not logged yet" and never "All good" (#395).
    nonisolated static func statusLines(for person: Person, cadence: Cadence?, referenceDate: Date) -> StatusLines {
        let calculator = FrequencyCalculator(referenceDate: referenceDate)
        let lastInTouch = person.lastTouchAt.map {
            let when = relativeDayText(from: $0, to: referenceDate, calculator: calculator)
            guard let phrase = person.lastTouchMethod.flatMap(methodPhrase) else { return "Last in touch \(when)" }
            return "Last in touch \(when), \(phrase)"
        } ?? "Not logged yet"

        if person.isPaused {
            return StatusLines(lastInTouch: lastInTouch, nextDue: "Paused", isOverdue: false)
        }
        if person.isSnoozed(at: referenceDate), let snoozedUntil = person.snoozedUntil {
            let until = shortDate(snoozedUntil, referenceDate: referenceDate)
            return StatusLines(lastInTouch: lastInTouch, nextDue: "Snoozed until \(until)", isOverdue: false)
        }

        // Keyed by the person's own cadence id: the view model fetched
        // `cadence` for exactly that id.
        guard let cadence else {
            return StatusLines(lastInTouch: lastInTouch, nextDue: nil, isOverdue: false)
        }
        let byId = [person.cadenceId: cadence]
        guard let due = calculator.effectiveDueDate(for: person, cadencesById: byId) else {
            return StatusLines(lastInTouch: lastInTouch, nextDue: nil, isOverdue: false)
        }

        if calculator.status(for: person, cadencesById: byId) == .overdue {
            let days = calculator.daysOverdue(for: person, cadencesById: byId)
            let text = days == 0 ? "Due today" : "\(days) day\(days == 1 ? "" : "s") past due"
            return StatusLines(lastInTouch: lastInTouch, nextDue: text, isOverdue: true)
        }
        return StatusLines(
            lastInTouch: lastInTouch,
            nextDue: "Next due \(shortDate(due, referenceDate: referenceDate))",
            isOverdue: false
        )
    }

    /// How a touch happened, for "Last in touch ..., by text" (DESIGN.md
    /// Person detail). Other has no phrase. Siri's `loggedPhrase` is separate.
    nonisolated static func methodPhrase(_ method: TouchMethod) -> String? {
        switch method {
        case .text: return "by text"
        case .call: return "by phone"
        case .irl: return "in person"
        case .email: return "by email"
        case .facetime: return "on FaceTime"
        case .other: return nil
        }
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
        date.shortDisplay(relativeTo: referenceDate)
    }
}
