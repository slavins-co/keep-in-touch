//
//  ExportRoundTripTests.swift
//  KeepInTouchTests
//
//  #546: the JSON export is the backup offered before "Erase all data", so
//  what a person has must survive export, an empty app and import. For people
//  already in the app, an import adds what is missing and never clears or
//  replaces what is there.
//

import CoreData
import XCTest
@testable import StayInTouch

@MainActor
final class ExportRoundTripTests: XCTestCase {

    /// One install: its own store, and the export and import on top of it.
    private struct Install {
        let people: CoreDataPersonRepository
        let cadences: CoreDataCadenceRepository
        let groups: CoreDataGroupRepository
        let touches: CoreDataTouchEventRepository
        let exporter: DataExportService
        let importer: DataImportService

        init() throws {
            let context = CoreDataTestStack().container.newBackgroundContext()
            people = CoreDataPersonRepository(context: context)
            cadences = CoreDataCadenceRepository(context: context)
            groups = CoreDataGroupRepository(context: context)
            touches = CoreDataTouchEventRepository(context: context)
            exporter = DataExportService(
                personRepository: people, cadenceRepository: cadences,
                groupRepository: groups, touchEventRepository: touches
            )
            importer = DataImportService(
                personRepository: people, cadenceRepository: cadences,
                groupRepository: groups, touchEventRepository: touches,
                backgroundWorkScheduler: CoreDataBackgroundWorkScheduler(contextFactory: { context })
            )
            try DefaultDataSeeder(context: context).seedIfNeeded()
        }
    }

    private var old: Install!
    private var new: Install!
    private var cadence: Cadence!
    private var group: StayInTouch.Group!

    /// Whole seconds: the file stores dates as ISO 8601 without fractions.
    private let now = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
    private func days(_ count: Double) -> Date { now.addingTimeInterval(count * 86_400) }

    override func setUp() async throws {
        try await super.setUp()
        old = try Install()
        new = try Install()
        cadence = TestFactory.makeCadence(name: "Every ten days", frequencyDays: 10, isDefault: false)
        group = TestFactory.makeGroup(name: "Book Club")
        try old.cadences.save(cadence)
        try old.groups.save(group)
    }

    override func tearDown() async throws {
        old = nil
        new = nil
        try await super.tearDown()
    }

    // MARK: - Helpers

    /// Every optional set, every switch away from its default.
    private func fullPerson(id: UUID = UUID()) -> Person {
        Person(
            identity: Person.Identity(
                id: id, cnIdentifier: "contact-1", displayName: "Sample Person", nickname: "Sam",
                initials: "SP", avatarColor: "#FF6B6B"
            ),
            cadenceId: cadence.id,
            groupIds: [group.id],
            isPaused: true,
            isTracked: true,
            birthday: Birthday(month: 5, day: 14, year: 1990),
            touchState: Person.TouchState(
                lastTouchAt: days(-3), lastTouchMethod: .call, lastTouchNotes: "Talked about the move",
                nextTouchNotes: "Ask about the new place", snoozedUntil: days(9), customDueDate: days(12),
                cadenceAddedAt: days(-40)
            ),
            notifications: Person.NotificationConfig(
                notificationsMuted: true, customBreachTime: LocalTime(hour: 7, minute: 45),
                birthdayNotificationsEnabled: false, preferredMessenger: .signal
            ),
            metadata: Person.Metadata(
                contactUnavailable: false, isDemoData: false,
                createdAt: days(-90), modifiedAt: days(-3), sortOrder: 0
            )
        )
    }

    private func saveWithHistory(_ person: Person, in install: Install) throws {
        try install.people.save(person)
        try install.touches.batchSave([
            TestFactory.makeTouchEvent(
                personId: person.id, at: days(-20), method: .irl, notes: "Coffee", timeOfDay: .morning
            ),
            TestFactory.makeTouchEvent(
                personId: person.id, at: days(-3), method: .call, notes: "Talked about the move", timeOfDay: .evening
            )
        ])
    }

    /// A field added later is nil here until someone sets it, which fails the
    /// test and points at the export.
    private func assertEverythingIsSet<T>(_ value: T) {
        for child in Mirror(reflecting: value).children {
            let field = Mirror(reflecting: child.value)
            XCTAssertFalse(
                field.displayStyle == .optional && field.children.isEmpty,
                "Set \(T.self).\(child.label ?? "?") in this test, so the export is checked for it"
            )
        }
    }

    private func moveToNewInstall() async throws {
        let url = try XCTUnwrap(old.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: url) }
        try await importFile(at: url)
    }

    private func importFile(at url: URL) async throws {
        let parsed = await new.importer.parseImportFile(url: url)
        _ = await new.importer.executeImport(try XCTUnwrap(parsed))
    }

    /// Imports a file holding one person, written by hand so a test can leave
    /// keys out, as files from older versions do.
    private func importPerson(id: UUID, _ fields: [String: Any]) async throws {
        let stamp = ISO8601DateFormatter().string(from: days(-90))
        var person: [String: Any] = [
            "id": id.uuidString, "displayName": "Sample Person", "groupIds": [String](), "groupNames": [String](),
            "isPaused": false, "createdAt": stamp, "modifiedAt": stamp
        ]
        person.merge(fields) { $1 }
        let file: [String: Any] = [
            "version": 3, "exportedAt": stamp, "cadences": [Any](), "groups": [Any](), "people": [person]
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("round-trip-\(UUID().uuidString).json")
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        try await importFile(at: url)
    }

    private func text(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }

    /// Someone already in the new install, with nothing optional filled in.
    private func saveBarePerson(lastTouchAt: Date? = nil) throws -> Person {
        let cadenceId = try XCTUnwrap(new.cadences.fetchAll().first).id
        var person = TestFactory.makePerson(name: "Sample Person", cadenceId: cadenceId, lastTouchAt: lastTouchAt)
        person.initials = "SP"
        try new.people.save(person)
        return person
    }

    // MARK: - Export, empty app, import

    func testRoundTrip_everyFieldOfAPersonComesBack() async throws {
        let original = fullPerson()
        assertEverythingIsSet(original)
        try saveWithHistory(original, in: old)

        try await moveToNewInstall()

        let restored = try XCTUnwrap(new.people.fetchAll().first)
        // What an import decides for itself; everything else must match.
        var expected = fullPerson(id: restored.id)
        expected.cnIdentifier = nil
        expected.avatarColor = restored.avatarColor
        expected.modifiedAt = restored.modifiedAt
        expected.cadenceId = try XCTUnwrap(new.cadences.fetchAll().first { $0.name == cadence.name }).id
        expected.groupIds = [try XCTUnwrap(new.groups.fetchAll().first { $0.name == group.name }).id]
        XCTAssertEqual(restored, expected)
    }

    func testRoundTrip_everyFieldOfAConnectionComesBack() async throws {
        let original = fullPerson()
        try saveWithHistory(original, in: old)

        try await moveToNewInstall()

        let restored = try XCTUnwrap(new.people.fetchAll().first)
        let before = old.touches.fetchAll(for: original.id)
        let after = new.touches.fetchAll(for: restored.id)
        before.forEach(assertEverythingIsSet)
        // Fresh ids and timestamps; everything else must match.
        let expected = zip(before, after).map { was, now in
            TouchEvent(
                id: now.id, personId: restored.id, at: was.at, method: was.method, notes: was.notes,
                timeOfDay: was.timeOfDay, createdAt: now.createdAt, modifiedAt: now.modifiedAt
            )
        }
        XCTAssertEqual(before.count, 2)
        XCTAssertEqual(after, expected)
    }

    func testRoundTrip_nothingLogged_keepsTheDueDate() async throws {
        var original = fullPerson()
        original.lastTouchAt = nil
        original.lastTouchMethod = nil
        original.lastTouchNotes = nil
        original.customDueDate = nil
        original.cadenceAddedAt = days(-8)
        try old.people.save(original)

        try await moveToNewInstall()

        let restored = try XCTUnwrap(new.people.fetchAll().first)
        let calculator = FrequencyCalculator(referenceDate: now)
        XCTAssertEqual(
            calculator.effectiveDueDate(for: restored, in: new.cadences.fetchAll()),
            calculator.effectiveDueDate(for: original, in: old.cadences.fetchAll())
        )
    }

    // MARK: - People already in the app

    func testImport_olderFile_clearsNothing() async throws {
        let cadenceId = try XCTUnwrap(new.cadences.fetchAll().first).id
        var stored = fullPerson()
        stored.cadenceId = cadenceId
        stored.groupIds = []
        stored.isPaused = false
        try new.people.save(stored)

        try await importPerson(id: stored.id, [:])

        var after = try XCTUnwrap(new.people.fetch(id: stored.id))
        after.modifiedAt = stored.modifiedAt
        XCTAssertEqual(after, stored)
    }

    func testImport_fillsWhatIsEmpty() async throws {
        let stored = try saveBarePerson()

        try await importPerson(id: stored.id, [
            "nickname": "Sam", "nextTouchNotes": "Ask about the new place",
            "snoozedUntil": text(days(9)), "customDueDate": text(days(12)),
            "customBreachTime": #"{"hour":7,"minute":45}"#, "notificationsMuted": true, "preferredMessenger": "signal"
        ])

        let after = try XCTUnwrap(new.people.fetch(id: stored.id))
        XCTAssertEqual(after.nickname, "Sam")
        XCTAssertEqual(after.nextTouchNotes, "Ask about the new place")
        XCTAssertEqual(after.snoozedUntil, days(9))
        XCTAssertEqual(after.customDueDate, days(12))
        XCTAssertEqual(after.customBreachTime, LocalTime(hour: 7, minute: 45))
        XCTAssertTrue(after.notificationsMuted)
        XCTAssertEqual(after.preferredMessenger, .signal)
    }

    func testImport_doesNotReplaceWhatIsThere() async throws {
        var stored = try saveBarePerson()
        stored.nickname = "Sammy"
        stored.nextTouchNotes = "Written after the export"
        stored.snoozedUntil = days(2)
        stored.customDueDate = days(4)
        stored.customBreachTime = LocalTime(hour: 20, minute: 0)
        stored.preferredMessenger = .whatsapp
        stored.notificationsMuted = true
        try new.people.save(stored)

        try await importPerson(id: stored.id, [
            "nickname": "Sam", "nextTouchNotes": "Older note",
            "snoozedUntil": text(days(9)), "customDueDate": text(days(12)),
            "customBreachTime": #"{"hour":7,"minute":45}"#, "notificationsMuted": false, "preferredMessenger": "signal"
        ])

        var after = try XCTUnwrap(new.people.fetch(id: stored.id))
        after.modifiedAt = stored.modifiedAt
        XCTAssertEqual(after, stored)
    }

    func testImport_newerConnectionInTheApp_winsOverTheFile() async throws {
        var stored = try saveBarePerson(lastTouchAt: days(-1))
        stored.lastTouchMethod = .irl
        stored.lastTouchNotes = "Lunch"
        try new.people.save(stored)

        try await importPerson(id: stored.id, [
            "lastTouchAt": text(days(-30)), "snoozedUntil": text(days(9)), "customDueDate": text(days(-2)),
            "touchEvents": [["id": UUID().uuidString, "at": text(days(-30)), "method": "Call"]]
        ])

        let after = try XCTUnwrap(new.people.fetch(id: stored.id))
        XCTAssertEqual(after.lastTouchAt, days(-1))
        XCTAssertEqual(after.lastTouchMethod, .irl)
        XCTAssertEqual(after.lastTouchNotes, "Lunch")
        // Logging a connection ends a snooze and a custom due date, so the
        // ones from before it must not come back.
        XCTAssertNil(after.snoozedUntil)
        XCTAssertNil(after.customDueDate)
        XCTAssertEqual(new.touches.fetchAll(for: stored.id).count, 1, "The older connection joins the history")
    }

    func testImport_newerConnectionInTheFile_bringsItsMethodAndNote() async throws {
        var stored = try saveBarePerson(lastTouchAt: days(-30))
        stored.lastTouchMethod = .irl
        stored.lastTouchNotes = "Lunch"
        try new.people.save(stored)

        try await importPerson(id: stored.id, [
            "lastTouchAt": text(days(-1)),
            "touchEvents": [
                ["id": UUID().uuidString, "at": text(days(-1)), "method": "Call", "notes": "Caught up"]
            ]
        ])

        let after = try XCTUnwrap(new.people.fetch(id: stored.id))
        XCTAssertEqual(after.lastTouchAt, days(-1))
        XCTAssertEqual(after.lastTouchMethod, .call)
        XCTAssertEqual(after.lastTouchNotes, "Caught up")
    }

    /// After an erase, onboarding adds people again before the import runs, on
    /// the default frequency and with their clock started that day.
    func testImport_movesSomeoneToTheirOldFrequency_withItsStartDate() async throws {
        var original = fullPerson()
        original.lastTouchAt = nil
        original.customDueDate = nil
        original.cadenceAddedAt = days(-8)
        try old.people.save(original)
        let stored = try saveBarePerson()

        try await moveToNewInstall()

        let after = try XCTUnwrap(new.people.fetch(id: stored.id))
        let moved = try XCTUnwrap(new.cadences.fetchAll().first { $0.name == cadence.name })
        XCTAssertEqual(new.people.fetchAll().count, 1, "Matched by name, not added twice")
        XCTAssertEqual(after.cadenceId, moved.id)
        XCTAssertEqual(after.cadenceAddedAt, days(-8))
    }

    // MARK: - The file

    func testImport_unusableValues_areIgnored() async throws {
        try await importPerson(id: UUID(), [
            "customBreachTime": #"{"hour":99,"minute":-1}"#, "preferredMessenger": "Pigeon", "snoozedUntil": "soon",
            "touchEvents": [
                ["id": UUID().uuidString, "at": text(days(-1)), "method": "Call", "timeOfDay": "Brunch"]
            ]
        ])

        let person = try XCTUnwrap(new.people.fetchAll().first)
        XCTAssertNil(person.customBreachTime)
        XCTAssertNil(person.preferredMessenger)
        XCTAssertNil(person.snoozedUntil)
        let event = try XCTUnwrap(new.touches.fetchAll(for: person.id).first)
        XCTAssertEqual(event.method, .call)
        XCTAssertNil(event.timeOfDay)
    }

    /// Keys are written into people's backups (I60), and phone numbers, emails
    /// and the Contacts identifier never are (I21, I34).
    func testExport_keysAndVersion() throws {
        try saveWithHistory(fullPerson(), in: old)
        let url = try XCTUnwrap(old.exporter.exportJSON().first)
        defer { try? FileManager.default.removeItem(at: url) }

        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let person = try XCTUnwrap((file["people"] as? [[String: Any]])?.first)
        let event = try XCTUnwrap((person["touchEvents"] as? [[String: Any]])?.first)

        XCTAssertEqual(file["version"] as? Int, 3)
        XCTAssertEqual(Set(person.keys), [
            "id", "displayName", "nickname", "cadenceId", "cadenceName", "cadenceAddedAt", "groupIds", "groupNames",
            "lastTouchAt", "nextTouchNotes", "isPaused", "snoozedUntil", "customDueDate", "customBreachTime",
            "notificationsMuted", "preferredMessenger", "birthday", "birthdayNotificationsEnabled",
            "createdAt", "modifiedAt", "touchEvents"
        ])
        XCTAssertEqual(Set(event.keys), ["id", "at", "method", "notes", "timeOfDay"])
    }
}
