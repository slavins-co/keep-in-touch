//
//  UnsavedChangesTests.swift
//  StayInTouchTests
//
//  #472 (P16): each editor sheet's dirty rule. A form is dirty when any field
//  differs from how it opened; only then do swipe-down and Cancel ask first.
//

import SwiftUI
import XCTest
@testable import StayInTouch

@MainActor
final class UnsavedChangesTests: XCTestCase {
    private let calendar = Calendar.current
    private var now: Date { Date() }

    // MARK: - Log sheet (I2: defaults Text and today)

    func test_logSheet_startsClean() {
        let start = LogTouchModal.startingDraft(now: now)
        XCTAssertEqual(start, TouchDraft(method: .text, notes: "", date: now, timeOfDay: nil))
    }

    func test_logSheet_typedNotesAreDirty() {
        let start = LogTouchModal.startingDraft(now: now)
        XCTAssertNotEqual(TouchDraft(method: .text, notes: "Coffee", date: now, timeOfDay: nil), start)
    }

    func test_logSheet_changedMethodDateOrTimeAreDirty() {
        let start = LogTouchModal.startingDraft(now: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
        XCTAssertNotEqual(TouchDraft(method: .call, notes: "", date: now, timeOfDay: nil), start)
        XCTAssertNotEqual(TouchDraft(method: .text, notes: "", date: yesterday, timeOfDay: nil), start)
        XCTAssertNotEqual(TouchDraft(method: .text, notes: "", date: now, timeOfDay: .evening), start)
    }

    func test_logSheet_sameDayAtAnotherTimeIsClean() {
        let start = LogTouchModal.startingDraft(now: now)
        let laterToday = calendar.startOfDay(for: now).addingTimeInterval(60)
        XCTAssertEqual(TouchDraft(method: .text, notes: "", date: laterToday, timeOfDay: nil), start)
    }

    // MARK: - Bulk sheet (I6: defaults In person; a batch edit opens prefilled)

    func test_bulkSheet_startsFromItsPrefill() {
        let start = BulkLogTouchModal.startingDraft(
            method: .call, notes: "Dinner", date: now, timeOfDay: .evening
        )
        XCTAssertEqual(start, TouchDraft(method: .call, notes: "Dinner", date: now, timeOfDay: .evening))
        XCTAssertEqual(
            BulkLogTouchModal.startingDraft(method: .irl, notes: "", date: now, timeOfDay: nil),
            TouchDraft(method: .irl, notes: "", date: now, timeOfDay: nil)
        )
    }

    func test_bulkSheet_batchEditWithChangedNotesIsDirty() {
        let start = BulkLogTouchModal.startingDraft(
            method: .call, notes: "Dinner", date: now, timeOfDay: .evening
        )
        XCTAssertNotEqual(TouchDraft(method: .call, notes: "Dinner at Joe's", date: now, timeOfDay: .evening), start)
    }

    // MARK: - Edit connection (I3: the date never changes)

    func test_editConnection_startsFromTheTouch() {
        let touch = TestFactory.makeTouchEvent(personId: UUID(), method: .email, notes: "Sent photos", timeOfDay: .morning)
        let start = EditTouchModal.startingDraft(for: touch)
        XCTAssertEqual(start, TouchDraft(method: .email, notes: "Sent photos", date: nil, timeOfDay: .morning))
    }

    func test_editConnection_clearedNotesAreDirty() {
        let touch = TestFactory.makeTouchEvent(personId: UUID(), notes: "Sent photos")
        let start = EditTouchModal.startingDraft(for: touch)
        XCTAssertNotEqual(TouchDraft(method: touch.method, notes: "", date: nil, timeOfDay: nil), start)
    }

    func test_editConnection_touchWithoutNotesStartsEmpty() {
        let touch = TestFactory.makeTouchEvent(personId: UUID(), notes: nil)
        XCTAssertEqual(EditTouchModal.startingDraft(for: touch).notes, "")
    }

    // MARK: - Frequency editor (I9)

    func test_frequencyEditor_newStartsBlank() {
        let start = CadenceEditorSheet.startingDraft(cadence: nil, isEffectiveDefault: nil)
        XCTAssertEqual(start, CadenceDraft(name: "", frequencyDays: 30, warningDays: 3, isDefault: false))
        XCTAssertNotEqual(CadenceDraft(name: "Close friends", frequencyDays: 30, warningDays: 3, isDefault: false), start)
    }

    func test_frequencyEditor_existingStartsFromTheCadenceAndBadge() {
        let cadence = TestFactory.makeCadence(name: "Weekly", frequencyDays: 7, isDefault: true)
        let start = CadenceEditorSheet.startingDraft(cadence: cadence, isEffectiveDefault: false)
        XCTAssertEqual(start, CadenceDraft(name: "Weekly", frequencyDays: 7, warningDays: 2, isDefault: false))
        XCTAssertNotEqual(CadenceDraft(name: "Weekly", frequencyDays: 8, warningDays: 2, isDefault: false), start)
    }

    // MARK: - Group editor (I10)

    func test_groupEditor_newIsCleanUntilNamed() {
        let start = GroupEditorSheet.startingColor(for: nil)
        XCTAssertFalse(GroupEditorSheet.isDirty(name: "", color: start, startingName: "", startingColor: start))
        XCTAssertTrue(GroupEditorSheet.isDirty(name: "Book club", color: start, startingName: "", startingColor: start))
    }

    func test_groupEditor_unchangedIsClean_renameOrRecolorIsDirty() {
        let group = TestFactory.makeGroup(name: "Work")
        let start = GroupEditorSheet.startingColor(for: group)
        XCTAssertFalse(GroupEditorSheet.isDirty(name: "Work", color: start, startingName: "Work", startingColor: start))
        XCTAssertTrue(GroupEditorSheet.isDirty(name: "Work friends", color: start, startingName: "Work", startingColor: start))
        XCTAssertTrue(GroupEditorSheet.isDirty(name: "Work", color: Color(hex: "#FF9F0A"), startingName: "Work", startingColor: start))
    }

    // MARK: - Birthday editor (I14)

    func test_birthdayEditor_startsFromTheBirthdayOrToday() {
        let birthday = Birthday(month: 2, day: 29, year: nil)
        XCTAssertEqual(BirthdayEditorSheet.startingDraft(birthday: birthday, now: now), BirthdayDraft(month: 2, day: 29))

        let today = BirthdayEditorSheet.startingDraft(birthday: nil, now: now)
        XCTAssertEqual(today.month, calendar.component(.month, from: now))
        XCTAssertEqual(today.day, calendar.component(.day, from: now))
    }

    func test_birthdayEditor_changedDayIsDirty() {
        let start = BirthdayEditorSheet.startingDraft(birthday: Birthday(month: 5, day: 4, year: nil), now: now)
        XCTAssertNotEqual(BirthdayDraft(month: 5, day: 5), start)
    }

    // MARK: - Copy

    func test_dialogWords() {
        XCTAssertEqual(UnsavedChangesCopy.discard, "Discard changes")
        XCTAssertEqual(UnsavedChangesCopy.keepEditing, "Keep editing")
    }

    // MARK: - Add from Contacts: the picks

    /// The steps after the picker hold a swipe down, which would lose the picks.
    func test_addFromContactsSteps_holdASwipeDown() async throws {
        let contacts = [ContactSummary(identifier: "1", displayName: "Sample Person", initials: "SP")]
        let cadences = [TestFactory.makeCadence(name: "Monthly", frequencyDays: 30)]
        let frequencies = SettingsCadenceAssignmentView(contacts: contacts, cadences: cadences, onImport: { _ in }, onCancel: {})
        let lastConnected = SettingsLastTouchSeedingView(contacts: contacts, onContinue: { _ in }, onCancel: {})
        let picker = NewContactsPickerView(contacts: contacts, currentTrackedCount: { 0 }, capSource: "test", onImport: { _ in }, onCancel: {})

        let holds = [
            try await holdsASwipeDown(frequencies),
            try await holdsASwipeDown(lastConnected),
            // Nobody picked yet: nothing to lose.
            try await holdsASwipeDown(picker.environmentObject(PurchaseManager.previewFree(store: CoreDataStack.make(inMemory: true, shouldSeedDefaults: true)))),
        ]
        XCTAssertEqual(holds, [true, true, false])
    }

    private func holdsASwipeDown(_ view: some View) async throws -> Bool {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let root = UIViewController()
        window.rootViewController = root
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let sheet = UIHostingController(rootView: view)
        await withCheckedContinuation { done in root.present(sheet, animated: false) { done.resume() } }
        try await Task.sleep(for: .milliseconds(300))
        return sheet.isModalInPresentation
    }
}
