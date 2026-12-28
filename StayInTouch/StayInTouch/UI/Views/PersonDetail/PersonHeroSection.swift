//
//  PersonHeroSection.swift
//  KeepInTouch
//

import SwiftUI

/// Person detail's title block and status (P17, #461; DESIGN.md Person
/// detail): the shown name, "Friend. Bi-Weekly.", the full name (when a nickname is shown) and the birthday
/// line on the leading edge, the cancelled stamp trailing (above the title
/// at accessibility sizes); then the status headline and body, Resume when
/// paused, and the contact-unavailable or not-linked block.
struct PersonHeroSection: View {
    @ObservedObject var viewModel: PersonDetailViewModel
    var onBirthdayEdit: () -> Void
    var onResumePrompt: () -> Void
    var onRemoveConfirm: () -> Void
    var onLinkContact: () -> Void
    /// Reports whether the name is on screen, so the inline navigation
    /// title can appear only once it has scrolled away.
    var onNameVisibilityChange: (Bool) -> Void = { _ in }
    /// True while the postmark is landing (P37).
    var postmarkIsLanding = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.showsNicknames) private var showsNicknames

    /// DESIGN.md Stamp sizes: 64 at Large, scaled with `.title`, cap 96.
    @ScaledMetric(relativeTo: .title) private var scaledStampWidth: CGFloat = StampSize.detail.base

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.block) {
            header
            PersonHeroStatusView(
                lines: statusLines,
                isPaused: viewModel.person.isPaused,
                onResume: onResumePrompt
            )
            if viewModel.person.contactUnavailable {
                PersonUnavailableBlock(onLinkContact: onLinkContact, onRemove: onRemoveConfirm)
            } else if viewModel.needsContactLink {
                PersonUnlinkedBlock(onLinkContact: onLinkContact)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Title block

    /// The stamp trails the title, top-aligned, at least 12 pt from the
    /// postmark ring; at accessibility sizes it sits above the title.
    @ViewBuilder
    private var header: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                stamp
                titleBlock
            }
        } else {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                titleBlock
                Spacer(minLength: 0)
                stamp
            }
        }
    }

    private var stamp: some View {
        CancelledStampView(
            cnIdentifier: viewModel.person.cnIdentifier,
            displayName: viewModel.person.displayName,
            avatarColor: viewModel.person.avatarColor,
            width: StampSize.detail.width(scaled: scaledStampWidth),
            postmark: viewModel.shownPostmark,
            isLanding: postmarkIsLanding,
            postmarkEventID: viewModel.shownPostmarkEventID
        )
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(viewModel.person.shownName(showsNicknames: showsNicknames))
                .font(DS.Typography.personName)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, DS.Spacing.xxs)
                .onScrollVisibilityChange(threshold: 0.2) { onNameVisibilityChange($0) }

            if let subtitle = Self.subtitle(groupNames: personGroups.map(\.name), cadenceName: viewModel.cadence?.name) {
                Text(subtitle)
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if showsNicknames, viewModel.person.displayNickname != nil {
                Text(viewModel.person.displayName)
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let birthday = viewModel.displayBirthday {
                Button(action: onBirthdayEdit) {
                    Label(Self.birthdayText(birthday, referenceDate: Date()), systemImage: Symbols.gift)
                        .font(DS.Typography.meta)
                        .frame(minHeight: DS.Spacing.tapTarget, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .foregroundStyle(DS.Colors.ink)
                .accessibilityHint("Opens the birthday editor")
            }
        }
    }

    // MARK: - Computed Properties

    private var personGroups: [Group] {
        viewModel.groups.filter { viewModel.person.groupIds.contains($0.id) }
    }

    private var statusLines: StatusLines {
        Self.statusLines(for: viewModel.shownStatusPerson, cadence: viewModel.cadence, referenceDate: Date())
    }

    // MARK: - Status (#407, P17)

    /// The status block's words: a New York headline and an SF Pro body
    /// (DESIGN.md Person detail). Only a past-due headline carries color.
    struct StatusLines: Equatable {
        /// "Time to reach out.", "Next due Jan 13.", "Tracking paused.",
        /// "Snoozed until Jan 13.", or nil when no due date can be derived.
        let headline: String?
        /// "9 days past due. Last in touch 3 weeks ago, by text.",
        /// "Due today. ...", "Last in touch 5 days ago, by email." or
        /// "Not logged yet."
        let body: String
        /// The last-in-touch phrase alone, with no period.
        let lastInTouch: String
        let isOverdue: Bool

        var accessibilityText: String {
            [headline, body].compactMap { $0 }.joined(separator: " ")
        }
    }

    /// Pure so it can be unit tested. A person with no logged touch reads
    /// "Not logged yet" and never "All good" (#395); "Last in touch" comes
    /// only from `lastTouchAt` (I27). Status follows `FrequencyCalculator`,
    /// so due today is past due (I23).
    nonisolated static func statusLines(for person: Person, cadence: Cadence?, referenceDate: Date) -> StatusLines {
        let calculator = FrequencyCalculator(referenceDate: referenceDate)
        let lastInTouch = person.lastTouchAt.map {
            let when = relativeDayText(from: $0, to: referenceDate, calculator: calculator)
            guard let phrase = person.lastTouchMethod.flatMap(methodPhrase) else { return "Last in touch \(when)" }
            return "Last in touch \(when), \(phrase)"
        } ?? "Not logged yet"
        let plain = { (headline: String?) in
            StatusLines(headline: headline, body: "\(lastInTouch).", lastInTouch: lastInTouch, isOverdue: false)
        }

        if person.isPaused {
            return plain("Tracking paused.")
        }
        if person.isSnoozed(at: referenceDate), let snoozedUntil = person.snoozedUntil {
            return plain("Snoozed until \(shortDate(snoozedUntil, referenceDate: referenceDate)).")
        }

        // Keyed by the person's own cadence id: the view model fetched
        // `cadence` for exactly that id.
        guard let cadence else { return plain(nil) }
        let byId = [person.cadenceId: cadence]
        guard let due = calculator.effectiveDueDate(for: person, cadencesById: byId) else { return plain(nil) }

        if calculator.status(for: person, cadencesById: byId) == .overdue {
            let days = calculator.daysOverdue(for: person, cadencesById: byId)
            let lead = days == 0 ? "Due today" : "\(days) day\(days == 1 ? "" : "s") past due"
            return StatusLines(
                headline: "Time to reach out.",
                body: "\(lead). \(lastInTouch).",
                lastInTouch: lastInTouch,
                isOverdue: true
            )
        }
        return plain("Next due \(shortDate(due, referenceDate: referenceDate)).")
    }

    /// "Friend, Work. Bi-Weekly.": groups, then the cadence by its own name
    /// (DESIGN.md Person detail). Nil when there is neither.
    nonisolated static func subtitle(groupNames: [String], cadenceName: String?) -> String? {
        let parts = [groupNames.isEmpty ? nil : groupNames.joined(separator: ", "), cadenceName]
            .compactMap { $0 }
        return parts.isEmpty ? nil : parts.map { "\($0)." }.joined(separator: " ")
    }

    /// "Birthday today", "Birthday tomorrow", otherwise "Birthday Jan 13".
    /// A Feb 29 birthday is observed on Feb 28 in common years (I14).
    nonisolated static func birthdayText(_ birthday: Birthday, referenceDate: Date) -> String {
        switch birthday.daysUntil(from: referenceDate) {
        case 0: return "Birthday today"
        case 1: return "Birthday tomorrow"
        default: return "Birthday \(birthday.formatted)"
        }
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
