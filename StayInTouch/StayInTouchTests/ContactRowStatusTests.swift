//
//  ContactRowStatusTests.swift
//  StayInTouchTests
//
//  Row copy for Home and Contacts (#405): text status, color only for
//  overdue and due soon, "Not logged yet" when nothing was ever logged.
//

import XCTest
import SwiftUI
@testable import StayInTouch

final class ContactRowStatusTests: XCTestCase {

    private func make(
        status: ContactStatus,
        daysUntilDue: Int?,
        daysSinceLogged: Int? = 4,
        isPaused: Bool = false,
        isSnoozed: Bool = false
    ) -> ContactRowStatus {
        ContactRowStatus(
            status: status,
            daysUntilDue: daysUntilDue,
            daysSinceLogged: daysSinceLogged,
            isPaused: isPaused,
            isSnoozed: isSnoozed
        )
    }

    // MARK: - Due text

    func test_overdue_readsOverdueByDays_inRed() {
        let row = make(status: .overdue, daysUntilDue: -3)
        XCTAssertEqual(row.dueText, "3 days past due")
        XCTAssertEqual(row.emphasis, .overdue)
    }

    func test_overdueByOneDay_isSingular() {
        XCTAssertEqual(make(status: .overdue, daysUntilDue: -1).dueText, "1 day past due")
    }

    func test_dueToday_readsDueToday_inRed() {
        let row = make(status: .overdue, daysUntilDue: 0)
        XCTAssertEqual(row.dueText, "Due today")
        XCTAssertEqual(row.emphasis, .overdue)
    }

    func test_dueSoon_tomorrow_inOrange() {
        let row = make(status: .dueSoon, daysUntilDue: 1)
        XCTAssertEqual(row.dueText, "Due tomorrow")
        XCTAssertEqual(row.emphasis, .dueSoon)
    }

    func test_dueSoon_inDays_inOrange() {
        let row = make(status: .dueSoon, daysUntilDue: 3)
        XCTAssertEqual(row.dueText, "Due in 3 days")
        XCTAssertEqual(row.emphasis, .dueSoon)
    }

    func test_dueLater_isPlainSecondary() {
        let row = make(status: .onTrack, daysUntilDue: 12)
        XCTAssertEqual(row.dueText, "Due in 12 days")
        XCTAssertEqual(row.emphasis, .none)
    }

    func test_paused_and_snoozed_haveNoColor() {
        let paused = make(status: .onTrack, daysUntilDue: -5, isPaused: true)
        XCTAssertEqual(paused.dueText, "Paused")
        XCTAssertEqual(paused.emphasis, .none)

        let snoozed = make(status: .onTrack, daysUntilDue: -5, isSnoozed: true)
        XCTAssertEqual(snoozed.dueText, "Snoozed")
        XCTAssertEqual(snoozed.emphasis, .none)
    }

    func test_noDueDate_hasNoDueText() {
        let row = make(status: .unknown, daysUntilDue: nil, daysSinceLogged: nil)
        XCTAssertNil(row.dueText)
        XCTAssertEqual(row.emphasis, .none)
    }

    // MARK: - Last logged text

    func test_notLoggedYet() {
        let row = make(status: .onTrack, daysUntilDue: 10, daysSinceLogged: nil)
        XCTAssertEqual(row.lastLoggedText, "Not logged yet")
    }

    func test_lastLogged_relativeBuckets() {
        XCTAssertEqual(make(status: .onTrack, daysUntilDue: 9, daysSinceLogged: 0).lastLoggedText, "Last in touch today")
        XCTAssertEqual(make(status: .onTrack, daysUntilDue: 9, daysSinceLogged: 1).lastLoggedText, "Last in touch yesterday")
        XCTAssertEqual(make(status: .onTrack, daysUntilDue: 9, daysSinceLogged: 6).lastLoggedText, "Last in touch 6 days ago")
        XCTAssertEqual(make(status: .onTrack, daysUntilDue: 9, daysSinceLogged: 21).lastLoggedText, "Last in touch 3 weeks ago")
        XCTAssertEqual(make(status: .onTrack, daysUntilDue: 9, daysSinceLogged: 7).lastLoggedText, "Last in touch 1 week ago")
        XCTAssertEqual(make(status: .overdue, daysUntilDue: -40, daysSinceLogged: 95).lastLoggedText, "Last in touch 3 months ago")
        XCTAssertEqual(make(status: .overdue, daysUntilDue: -300, daysSinceLogged: 400).lastLoggedText, "Last in touch over a year ago")
    }

    func test_lastLogged_monthsUseCalendarMonths_neverTwelve() {
        func text(_ days: Int) -> String {
            make(status: .onTrack, daysUntilDue: 9, daysSinceLogged: days).lastLoggedText
        }
        XCTAssertEqual(text(359), "Last in touch 11 months ago")
        XCTAssertEqual(text(360), "Last in touch 11 months ago")
        XCTAssertEqual(text(364), "Last in touch 11 months ago")
        XCTAssertEqual(text(365), "Last in touch over a year ago")
    }

    // MARK: - Days column (P10, I27)

    func test_daysColumn_countsDaysSinceLastLogged() {
        let row = make(status: .overdue, daysUntilDue: -3, daysSinceLogged: 9)
        XCTAssertEqual(row.daysSinceLogged, 9)
        XCTAssertEqual(row.daysColumnText, "9")
    }

    func test_daysColumn_threeDigitsAndZero() {
        XCTAssertEqual(make(status: .overdue, daysUntilDue: -90, daysSinceLogged: 120).daysColumnText, "120")
        XCTAssertEqual(make(status: .onTrack, daysUntilDue: 7, daysSinceLogged: 0).daysColumnText, "0")
    }

    func test_daysColumn_nothingLogged_isEnDash() {
        let row = make(status: .onTrack, daysUntilDue: 10, daysSinceLogged: nil)
        XCTAssertNil(row.daysSinceLogged)
        XCTAssertEqual(row.daysColumnText, "\u{2013}")
    }

    func test_daysColumn_fromPerson_usesLastTouchAtOnly() {
        let calendar = Calendar.current
        let now = Date()
        let cadenceId = UUID()
        let cadence = Cadence(id: cadenceId, name: "Monthly", frequencyDays: 30, warningDays: 5, colorHex: nil,
                              isDefault: true, sortOrder: 0, createdAt: now, modifiedAt: now)
        let logged = TestFactory.makePerson(
            name: "Kate", cadenceId: cadenceId,
            lastTouchAt: calendar.date(byAdding: .day, value: -9, to: now)
        )
        let calculator = FrequencyCalculator(referenceDate: now)
        XCTAssertEqual(ContactRowStatus(person: logged, calculator: calculator, cadencesById: [cadenceId: cadence]).daysColumnText, "9")

        let neverLogged = TestFactory.makePerson(name: "Ann", cadenceId: cadenceId, lastTouchAt: nil)
        XCTAssertEqual(ContactRowStatus(person: neverLogged, calculator: calculator, cadencesById: [cadenceId: cadence]).daysColumnText, "\u{2013}")
    }

    func test_daysSinceLastTouchLine_forAccessibilitySizes() {
        XCTAssertEqual(make(status: .overdue, daysUntilDue: -3, daysSinceLogged: 9).daysSinceLastTouchText, "9 days since last touch")
        XCTAssertEqual(make(status: .onTrack, daysUntilDue: 9, daysSinceLogged: 1).daysSinceLastTouchText, "1 day since last touch")
        XCTAssertEqual(make(status: .onTrack, daysUntilDue: 9, daysSinceLogged: nil).daysSinceLastTouchText, "Not logged yet")
    }

    // MARK: - AX layout switch

    func test_stackedLayout_atAccessibilitySizesOnly() {
        XCTAssertFalse(RegisterRow.usesStackedLayout(for: .large))
        XCTAssertFalse(RegisterRow.usesStackedLayout(for: .xLarge))
        XCTAssertFalse(RegisterRow.usesStackedLayout(for: .xxLarge))
        XCTAssertFalse(RegisterRow.usesStackedLayout(for: .xxxLarge))
        XCTAssertTrue(RegisterRow.usesStackedLayout(for: .accessibility1))
        XCTAssertTrue(RegisterRow.usesStackedLayout(for: .accessibility5))
    }

    // MARK: - VoiceOver

    func test_accessibilityLabel_combinesNameLastTalkedAndDue() {
        let label = RegisterRow.accessibilityLabel(
            name: "Sample Person",
            nickname: nil,
            birthdayToday: false,
            rowStatus: make(status: .dueSoon, daysUntilDue: 2, daysSinceLogged: 21),
            groupNames: []
        )
        XCTAssertEqual(label, "Sample Person, last in touch 3 weeks ago, due in 2 days")
    }

    func test_accessibilityLabel_pastDueRowKeepsReachOut() {
        let label = RegisterRow.accessibilityLabel(
            name: "Sample Person",
            nickname: nil,
            birthdayToday: false,
            rowStatus: make(status: .overdue, daysUntilDue: -3, daysSinceLogged: 21),
            groupNames: []
        )
        XCTAssertEqual(label, "Sample Person, last in touch 3 weeks ago, reach out, 3 days past due")
    }

    func test_accessibilityLabel_includesBirthdayNicknameAndGroups() {
        let label = RegisterRow.accessibilityLabel(
            name: "Sample Person",
            nickname: "Sam",
            birthdayToday: true,
            rowStatus: make(status: .overdue, daysUntilDue: -3, daysSinceLogged: nil),
            groupNames: ["Family", "Book club"]
        )
        XCTAssertEqual(
            label,
            "Sample Person, also known as Sam, birthday today, not logged yet, reach out, 3 days past due, groups Family, Book club"
        )
    }

    func test_selectHint_saysWhatTheTapDoes() {
        XCTAssertEqual(RegisterRow.selectHint(isSelected: false), "Adds to the selection")
        XCTAssertEqual(RegisterRow.selectHint(isSelected: true), "Removes from the selection")
    }

    // MARK: - Avatar contrast

    func test_lightModeAvatarInitials_passContrastOnEveryPaletteColor() {
        for entry in AvatarColors.entries {
            let ratio = AvatarColors.contrastRatio(entry.lightHex, AvatarColors.lightModeTextHex(forBackground: entry.lightHex))
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "Initials on \(entry.lightHex) are \(ratio):1")
        }
    }

    func test_darkModeAvatarInitials_passContrastOnEveryPaletteColor() {
        for entry in AvatarColors.entries {
            let ratio = AvatarColors.contrastRatio(entry.darkBackgroundHex, entry.darkTextHex)
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "Dark initials on \(entry.darkBackgroundHex) are \(ratio):1")
        }
    }

    func test_unknownBackground_picksHigherContrastInk() {
        XCTAssertEqual(AvatarColors.lightModeTextHex(forBackground: "#FFFF00"), AvatarColors.darkInkHex)
        XCTAssertEqual(AvatarColors.lightModeTextHex(forBackground: "#000080"), "FFFFFF")
    }

    func test_emptyOrMalformedAvatarColor_resolvesToContrastSafeFallback() {
        for hex in ["", "   ", "#12345", "zzzzzz", "#1234567"] {
            let resolved = AvatarColors.resolvedHex(hex)
            XCTAssertEqual(resolved, AvatarColors.fallbackEntry.lightHex, "\(hex)")
            let ratio = AvatarColors.contrastRatio(resolved, AvatarColors.lightModeTextHex(forBackground: resolved))
            XCTAssertGreaterThanOrEqual(ratio, 4.5)
        }
        XCTAssertEqual(AvatarColors.resolvedHex("#4ECDC4"), "#4ECDC4")
        XCTAssertEqual(AvatarColors.lightModeTextHex(forBackground: "not a color"), AvatarColors.fallbackEntry.lightTextHex)
    }

    func test_threeDigitHex_isExpandedBeforeLuminance() {
        XCTAssertEqual(AvatarColors.rgbHex("#FA3"), "FFAA33")
        XCTAssertEqual(AvatarColors.contrastRatio("#FFF", "#000"), 21, accuracy: 0.001)
        XCTAssertEqual(AvatarColors.lightModeTextHex(forBackground: "#FFF"), AvatarColors.darkInkHex)
        XCTAssertEqual(AvatarColors.lightModeTextHex(forBackground: "#000"), "FFFFFF")
    }
}
