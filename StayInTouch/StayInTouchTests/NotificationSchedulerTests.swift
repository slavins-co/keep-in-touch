//
//  NotificationSchedulerTests.swift
//  KeepInTouchTests
//

import XCTest
@testable import StayInTouch

@MainActor
final class NotificationSchedulerTests: XCTestCase {

    private var mockNotificationCenter: MockUserNotificationCenter!
    private var mockPersonRepo: MockPersonRepository!
    private var mockCadenceRepo: MockCadenceRepository!
    private var mockSettingsRepo: MockSettingsRepository!
    private var sut: NotificationScheduler!
    private var nicknameSuite = ""
    private var nicknameStore = NicknameDisplayStore()

    private let cadenceId = UUID()

    override func setUp() async throws {
        try await super.setUp()
        mockNotificationCenter = MockUserNotificationCenter()
        mockPersonRepo = MockPersonRepository()
        mockCadenceRepo = MockCadenceRepository()
        mockSettingsRepo = MockSettingsRepository()
        nicknameSuite = "NotificationSchedulerTests-\(UUID())"
        nicknameStore = NicknameDisplayStore(defaults: try XCTUnwrap(UserDefaults(suiteName: nicknameSuite)))
        sut = NotificationScheduler(
            settingsRepository: mockSettingsRepo,
            personRepository: mockPersonRepo,
            cadenceRepository: mockCadenceRepo,
            notificationCenter: mockNotificationCenter,
            nicknameDisplayStore: nicknameStore
        )
    }

    override func tearDown() async throws {
        UserDefaults(suiteName: nicknameSuite)?.removePersistentDomain(forName: nicknameSuite)
        sut = nil
        mockNotificationCenter = nil
        mockPersonRepo = nil
        mockCadenceRepo = nil
        mockSettingsRepo = nil
        try await super.tearDown()
    }

    // MARK: - Overlapping runs

    func testOverlappingRunsDoNotInterleave() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perPerson)
        mockCadenceRepo.cadences = [TestFactory.makeCadence(id: cadenceId)]
        mockPersonRepo.people = [TestFactory.makePerson(
            name: "Sample Person",
            cadenceId: cadenceId,
            lastTouchAt: Date(timeIntervalSinceNow: -30 * 86_400)
        )]
        let scheduler = sut!
        let people = mockPersonRepo!
        var second: Task<Void, Never>?
        mockNotificationCenter.duringFirstSetBadge = { @MainActor in
            // While the first run is mid-flight the person gets logged and a
            // second run is requested.
            people.people = []
            second = Task { await scheduler.scheduleAll() }
            for _ in 0..<50 { await Task.yield() }
        }

        await sut.scheduleAll()
        await second?.value

        XCTAssertTrue(
            mockNotificationCenter.addedRequests.isEmpty,
            "the older run must not add reminders after the newer one cleared them"
        )
    }

    // MARK: - Helpers

    private func makeSettingsWithNotifications(
        grouping: NotificationGrouping = .perType,
        notificationsEnabled: Bool = true,
        badgeShowDueSoon: Bool = false,
        digestEnabled: Bool = false,
        hideNames: Bool = false,
        birthdayNotificationsEnabled: Bool = false,
        birthdayIgnoreSnoozePause: Bool = true
    ) -> AppSettings {
        AppSettings(
            id: AppSettings.singletonId,
            theme: .system,
            notificationsEnabled: notificationsEnabled,
            breachTimeOfDay: LocalTime(hour: 9, minute: 0),
            digestEnabled: digestEnabled,
            digestDay: .friday,
            digestTime: LocalTime(hour: 18, minute: 0),
            notificationGrouping: grouping,
            badgeCountShowDueSoon: badgeShowDueSoon,
            dueSoonWindowDays: 3,
            demoModeEnabled: false,
            analyticsEnabled: false,
            hideContactNamesInNotifications: hideNames,
            birthdayNotificationsEnabled: birthdayNotificationsEnabled,
            birthdayNotificationTime: LocalTime(hour: 9, minute: 0),
            birthdayIgnoreSnoozePause: birthdayIgnoreSnoozePause,
            lastContactsSyncAt: nil,
            onboardingCompleted: true,
            appVersion: ""
        )
    }

    private func makeOverduePerson(name: String = "Alice", customBreachTime: LocalTime? = nil) -> Person {
        let lastTouch = Calendar.current.date(byAdding: .day, value: -14, to: Date())!
        var person = TestFactory.makePerson(
            name: name,
            cadenceId: cadenceId,
            lastTouchAt: lastTouch,
            lastTouchMethod: .call
        )
        person.customBreachTime = customBreachTime
        person.cadenceAddedAt = lastTouch
        return person
    }

    private func makeDueSoonPerson(name: String = "Bob") -> Person {
        let lastTouch = Calendar.current.date(byAdding: .day, value: -6, to: Date())!
        var person = TestFactory.makePerson(
            name: name,
            cadenceId: cadenceId,
            lastTouchAt: lastTouch,
            lastTouchMethod: .text
        )
        person.cadenceAddedAt = lastTouch
        return person
    }

    private func makeDueTodayPerson(name: String = "Carol") -> Person {
        let lastTouch = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
        var person = TestFactory.makePerson(
            name: name,
            cadenceId: cadenceId,
            lastTouchAt: lastTouch,
            lastTouchMethod: .irl
        )
        person.cadenceAddedAt = lastTouch
        return person
    }

    private func seedWeeklyGroup() {
        mockCadenceRepo.cadences = [TestFactory.makeCadence(id: cadenceId, name: "Weekly", frequencyDays: 7)]
    }

    // MARK: - Notifications Disabled

    func testScheduleAll_notificationsDisabled_clearsAndSetsBadgeZero() async {
        mockSettingsRepo.settings = TestFactory.makeSettings()  // notificationsEnabled = false
        mockPersonRepo.people = [makeOverduePerson()]
        seedWeeklyGroup()

        await sut.scheduleAll()

        XCTAssertEqual(mockNotificationCenter.removeAllCallCount, 1, "Should clear existing notifications")
        XCTAssertEqual(mockNotificationCenter.badgeCounts, [0], "Should set badge to zero")
        XCTAssertTrue(mockNotificationCenter.addedRequests.isEmpty, "Should not schedule any notifications")
    }

    // MARK: - iOS permission off (#437)

    func testScheduleAll_notAuthorized_addsNothingAndClearsBadge() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        mockPersonRepo.people = [makeOverduePerson(), makePersonWithBirthday(birthday: Birthday(month: 7, day: 4, year: nil))]
        seedWeeklyGroup()

        var runs = 0
        for status in [UNAuthorizationStatus.denied, .notDetermined] {
            mockNotificationCenter.status = status
            await sut.scheduleAll()
            runs += 1

            XCTAssertEqual(mockNotificationCenter.removeAllCallCount, runs, "Clears the queue while status is \(status.rawValue)")
            XCTAssertTrue(mockNotificationCenter.addedRequests.isEmpty, "No requests while status is \(status.rawValue)")
            XCTAssertEqual(mockNotificationCenter.badgeCounts, Array(repeating: 0, count: runs), "Badge cleared while status is \(status.rawValue)")
        }
    }

    func testScheduleAll_authorizationRestored_bringsBackStoredReminders() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: false)
        mockPersonRepo.people = [makeOverduePerson()]
        seedWeeklyGroup()

        mockNotificationCenter.status = .denied
        await sut.scheduleAll()
        XCTAssertTrue(mockNotificationCenter.addedRequests.isEmpty)
        XCTAssertTrue(mockSettingsRepo.settings?.notificationsEnabled == true, "Stored preference is untouched")

        mockNotificationCenter.status = .authorized
        await sut.scheduleAll()
        XCTAssertFalse(mockNotificationCenter.addedRequests.isEmpty, "Reminders return once permission does")
        XCTAssertEqual(mockNotificationCenter.badgeCounts.last, 1)
    }

    // MARK: - No Settings

    func testScheduleAll_noSettings_doesNothing() async {
        mockSettingsRepo.settings = nil

        await sut.scheduleAll()

        XCTAssertEqual(mockNotificationCenter.removeAllCallCount, 0)
        XCTAssertTrue(mockNotificationCenter.badgeCounts.isEmpty)
        XCTAssertTrue(mockNotificationCenter.addedRequests.isEmpty)
    }

    // MARK: - Clears Before Scheduling

    func testScheduleAll_clearsExistingRequestsFirst() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications()
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson()]

        await sut.scheduleAll()

        XCTAssertGreaterThanOrEqual(mockNotificationCenter.removeAllCallCount, 1, "Should clear before scheduling")

        // Verify removeAll happens before any add
        if let removeIndex = mockNotificationCenter.operations.firstIndex(where: {
            if case .removeAll = $0 { return true }; return false
        }), let addIndex = mockNotificationCenter.operations.firstIndex(where: {
            if case .add = $0 { return true }; return false
        }) {
            XCTAssertLessThan(removeIndex, addIndex, "removeAll must happen before first add")
        }
    }

    // MARK: - Empty People

    func testScheduleAll_emptyPeople_schedulesNothing() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications()
        seedWeeklyGroup()
        mockPersonRepo.people = []

        await sut.scheduleAll()

        XCTAssertTrue(mockNotificationCenter.addedRequests.isEmpty, "No people means no notifications")
        XCTAssertEqual(mockNotificationCenter.badgeCounts.last, 0, "Badge should be zero with no people")
    }

    // MARK: - Per-Type Grouping

    func testPerTypeGrouping_schedulesOneRequestPerType() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perType)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(), makeDueSoonPerson(), makeDueTodayPerson()]

        await sut.scheduleAll()

        let identifiers = mockNotificationCenter.addedRequests.map(\.identifier)
        XCTAssertTrue(identifiers.contains(NotificationIdentifier.dailyOverdue), "Should schedule overdue notification")
        XCTAssertTrue(identifiers.contains(NotificationIdentifier.dailyDueSoon), "Should schedule due-soon notification")
        XCTAssertTrue(identifiers.contains(NotificationIdentifier.dailyDueToday), "Should schedule due-today notification")
    }

    // MARK: - Per-Day Grouping

    func testPerDayGrouping_schedulesSingleCombinedRequest() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perDay)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(), makeDueSoonPerson()]

        await sut.scheduleAll()

        let identifiers = mockNotificationCenter.addedRequests.map(\.identifier)
        XCTAssertTrue(identifiers.contains(NotificationIdentifier.dailyCombined), "Should schedule combined daily notification")
        XCTAssertFalse(identifiers.contains(NotificationIdentifier.dailyOverdue), "Should not schedule per-type notifications")
    }

    // MARK: - Per-Person Grouping

    func testPerPersonGrouping_schedulesOneRequestPerPerson() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perPerson)
        seedWeeklyGroup()
        let alice = makeOverduePerson(name: "Alice")
        let bob = makeOverduePerson(name: "Bob")
        mockPersonRepo.people = [alice, bob]

        await sut.scheduleAll()

        let identifiers = mockNotificationCenter.addedRequests.map(\.identifier)
        XCTAssertTrue(identifiers.contains("\(NotificationIdentifier.dailyOverdue)_\(alice.id.uuidString)"))
        XCTAssertTrue(identifiers.contains("\(NotificationIdentifier.dailyOverdue)_\(bob.id.uuidString)"))
    }

    // MARK: - Badge Count

    func testBadgeCount_overdueOnly() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(badgeShowDueSoon: false)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(), makeDueSoonPerson()]

        await sut.scheduleAll()

        // Badge should only count overdue, not due-soon
        let finalBadge = mockNotificationCenter.badgeCounts.last
        XCTAssertNotNil(finalBadge)
        XCTAssertEqual(finalBadge, 1, "Badge should count only overdue person (1), not due-soon")
    }

    func testBadgeCount_includesDueSoon() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(badgeShowDueSoon: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(), makeDueSoonPerson()]

        await sut.scheduleAll()

        let finalBadge = mockNotificationCenter.badgeCounts.last
        XCTAssertNotNil(finalBadge)
        XCTAssertEqual(finalBadge, 2, "Badge should count overdue (1) + due-soon (1)")
    }

    // MARK: - Weekly Digest

    func testWeeklyDigest_scheduledWhenEnabled() async {
        // Two people: digest fires (dedup only suppresses single-person case)
        mockSettingsRepo.settings = makeSettingsWithNotifications(digestEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(name: "Alice"), makeOverduePerson(name: "Bob")]

        await sut.scheduleAll()

        let identifiers = mockNotificationCenter.addedRequests.map(\.identifier)
        XCTAssertTrue(identifiers.contains(NotificationIdentifier.weeklyDigest), "Digest should be scheduled when there are multiple people")
    }

    func testWeeklyDigest_notScheduledWhenDisabled() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(digestEnabled: false)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson()]

        await sut.scheduleAll()

        let identifiers = mockNotificationCenter.addedRequests.map(\.identifier)
        XCTAssertFalse(identifiers.contains(NotificationIdentifier.weeklyDigest), "Digest should not be scheduled when disabled")
    }

    // MARK: - Digest Deduplication (#230)

    func testWeeklyDigest_suppressedForSinglePersonWhenDailyEnabled() async {
        // Single person + daily notifications enabled → digest is redundant, suppress it
        mockSettingsRepo.settings = makeSettingsWithNotifications(digestEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson()]

        await sut.scheduleAll()

        let identifiers = mockNotificationCenter.addedRequests.map(\.identifier)
        XCTAssertFalse(identifiers.contains(NotificationIdentifier.weeklyDigest),
                       "Digest should be suppressed for a single person when daily breach notifications are also enabled")
    }

    func testWeeklyDigest_suppressedWhenEmpty() async {
        // No overdue people → digest is not scheduled regardless of settings
        mockSettingsRepo.settings = makeSettingsWithNotifications(digestEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = []

        await sut.scheduleAll()

        let identifiers = mockNotificationCenter.addedRequests.map(\.identifier)
        XCTAssertFalse(identifiers.contains(NotificationIdentifier.weeklyDigest),
                       "Digest should not be scheduled when there are no overdue people")
    }

    // MARK: - Custom Breach Time

    func testCustomOverrides_scheduledWithCustomIdentifier() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications()
        seedWeeklyGroup()
        let customTime = LocalTime(hour: 8, minute: 30)
        let person = makeOverduePerson(name: "Custom", customBreachTime: customTime)
        mockPersonRepo.people = [person]

        await sut.scheduleAll()

        let identifiers = mockNotificationCenter.addedRequests.map(\.identifier)
        let expectedId = "\(NotificationIdentifier.dailyOverdue)_custom_\(person.id.uuidString)"
        XCTAssertTrue(identifiers.contains(expectedId), "Custom breach time should use custom identifier")
        // Should NOT appear in the standard overdue list
        XCTAssertFalse(identifiers.contains(NotificationIdentifier.dailyOverdue), "Custom person should not trigger standard overdue notification")
    }

    // MARK: - Register Categories

    func testRegisterCategories_setsPersonAndBirthdayCategories() throws {
        sut.registerCategories()

        XCTAssertEqual(mockNotificationCenter.categoriesSet.count, 2)
        let identifiers = Set(mockNotificationCenter.categoriesSet.map(\.identifier))
        XCTAssertTrue(identifiers.contains(NotificationIdentifier.categoryPerson))
        XCTAssertTrue(identifiers.contains(NotificationIdentifier.categoryBirthday))
        for category in mockNotificationCenter.categoriesSet {
            XCTAssertEqual(category.actions.count, 1)
            let action = try XCTUnwrap(category.actions.first)
            XCTAssertEqual(action.identifier, NotificationIdentifier.actionLogConnection)
        }
    }

    // MARK: - Notification Content

    func testSinglePersonNotification_containsPersonName() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perPerson)
        seedWeeklyGroup()
        let person = makeOverduePerson(name: "Sarah Chen")
        mockPersonRepo.people = [person]

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first)
        XCTAssertTrue(request.content.body.contains("Sarah"), "Notification body should contain person's name")
    }

    func testSinglePersonNotification_usesNicknameWhenOn() async throws {
        nicknameStore.showsNicknames = true
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perPerson)
        seedWeeklyGroup()
        var person = makeOverduePerson(name: "Margaret Slavin")
        person.nickname = "Mom"
        mockPersonRepo.people = [person]

        await sut.scheduleAll()

        let body = try XCTUnwrap(mockNotificationCenter.addedRequests.first).content.body
        XCTAssertTrue(body.contains("Mom"), body)
        XCTAssertFalse(body.contains("Margaret"), body)
    }

    func testSinglePersonNotification_usesFullNameWhenOff() async throws {
        nicknameStore.showsNicknames = false
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perPerson)
        seedWeeklyGroup()
        var person = makeOverduePerson(name: "Margaret Slavin")
        person.nickname = "Mom"
        mockPersonRepo.people = [person]

        await sut.scheduleAll()

        let body = try XCTUnwrap(mockNotificationCenter.addedRequests.first).content.body
        XCTAssertTrue(body.contains("Margaret Slavin"), body)
        XCTAssertFalse(body.contains("Mom"), body)
    }

    func testGroupedPreview_usesNicknameOrFirstName() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perType)
        seedWeeklyGroup()
        var mom = makeOverduePerson(name: "Margaret Slavin")
        mom.nickname = "Mom"
        mockPersonRepo.people = [mom, makeOverduePerson(name: "Bob Jones")]

        nicknameStore.showsNicknames = true
        await sut.scheduleAll()
        let on = mockNotificationCenter.addedRequests.map(\.content.body).joined(separator: "|")
        XCTAssertTrue(on.contains("Mom"), on)
        XCTAssertFalse(on.contains("Margaret"), on)

        mockNotificationCenter.addedRequests.removeAll()
        nicknameStore.showsNicknames = false
        await sut.scheduleAll()
        let off = mockNotificationCenter.addedRequests.map(\.content.body).joined(separator: "|")
        XCTAssertTrue(off.contains("Margaret"), off)
        XCTAssertFalse(off.contains("Mom"), off)
    }

    func testHideNames_stillWinsOverNickname() async throws {
        nicknameStore.showsNicknames = true
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perPerson, hideNames: true)
        seedWeeklyGroup()
        var person = makeOverduePerson(name: "Margaret Slavin")
        person.nickname = "Mom"
        mockPersonRepo.people = [person]

        await sut.scheduleAll()

        let body = try XCTUnwrap(mockNotificationCenter.addedRequests.first).content.body
        XCTAssertFalse(body.contains("Mom"), body)
    }

    func testNotification_hasBadgeCount() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications()
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson()]

        await sut.scheduleAll()

        let request = mockNotificationCenter.addedRequests.first
        XCTAssertNotNil(request?.content.badge, "Notification should include badge count")
    }

    func testNotification_usesRepeatingCalendarTrigger() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications()
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson()]

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first)
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger, "Should use calendar trigger")
        XCTAssertTrue(trigger.repeats, "Trigger should repeat")
    }

    // MARK: - Voice (P33)

    func testDailyTitles_followVoiceTable() {
        XCTAssertEqual(DailyNotificationType.overdue.title, "Reach out")
        XCTAssertEqual(DailyNotificationType.dueToday.title, "Due today")
        XCTAssertEqual(DailyNotificationType.dueSoon.title, "Coming up")
    }

    func testDailyBodies_neverRepeatTheTitle() {
        let titles: [DailyNotificationType] = [.overdue, .dueToday, .dueSoon]
        let bodies = NotificationScheduler.singlePersonTemplates.map { String(format: $0, "Kate") }
            + NotificationScheduler.multiPersonTemplates.map { String(format: $0, 3, "Kate") }
            + NotificationScheduler.privateSinglePersonTemplates
            + NotificationScheduler.privateMultiPersonTemplates.map { String(format: $0, 3) }
        for body in bodies {
            for type in titles {
                XCTAssertFalse(body.lowercased().hasPrefix(type.title.lowercased()),
                               "Body repeats the \"\(type.title)\" title: \(body)")
            }
        }
        XCTAssertTrue(NotificationScheduler.singlePersonTemplates.contains("Time to reach out to %@."))
    }

    func testTemplates_plainShortAndTrue() {
        let longName = "Katherine Bellweather"
        let named = NotificationScheduler.singlePersonTemplates
            + NotificationScheduler.birthdayTemplates
            + NotificationScheduler.leapDayBirthdayTemplates
        let bodies = named.map { String(format: $0, longName) }
            + NotificationScheduler.multiPersonTemplates.map { String(format: $0, 12, "Katherine, Christabel, Maximilian") }
            + NotificationScheduler.privateMultiPersonTemplates.map { String(format: $0, 12) }
            + NotificationScheduler.privateSinglePersonTemplates
            + NotificationScheduler.privateBirthdayTemplates
            + NotificationScheduler.privateLeapDayBirthdayTemplates
        for body in bodies {
            XCTAssertFalse(body.contains("!"), "No exclamation marks: \(body)")
            XCTAssertFalse(body.contains("\u{2014}"), "No em dashes: \(body)")
            XCTAssertFalse(body.unicodeScalars.contains { $0.properties.isEmojiPresentation }, "No emoji: \(body)")
            XCTAssertLessThanOrEqual(body.count, 80, "Bodies stay under about 80 characters: \(body)")
            XCTAssertTrue(body.hasSuffix("."), "Bodies are sentences: \(body)")
        }
    }

    func testHiddenTemplates_existForEveryNamedKind() {
        XCTAssertFalse(NotificationScheduler.privateSinglePersonTemplates.isEmpty)
        XCTAssertFalse(NotificationScheduler.privateMultiPersonTemplates.isEmpty)
        XCTAssertFalse(NotificationScheduler.privateBirthdayTemplates.isEmpty)
        XCTAssertFalse(NotificationScheduler.privateLeapDayBirthdayTemplates.isEmpty)
    }

    func testBirthday_groupedHiddenNames_bodyCountsWithoutNames() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(hideNames: true, birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = ["Alice", "Bob", "Carol"].map {
            makePersonWithBirthday(name: $0, birthday: Birthday(month: 6, day: 10, year: nil))
        }

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        XCTAssertEqual(request.content.body, "3 people have birthdays today.")
    }

    func testBirthday_twoPeopleSameBirthday_bodyReadsAsASentence() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = ["Alice", "Bob"].map {
            makePersonWithBirthday(name: $0, birthday: Birthday(month: 6, day: 10, year: nil))
        }

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        XCTAssertEqual(request.content.title, "Birthdays today")
        XCTAssertEqual(request.content.body, "Alice and Bob have birthdays today.")
    }

    // MARK: - Hide Names in Notifications

    func testHideNames_perTypeSinglePerson_omitsName() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(hideNames: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(name: "Alice")]

        await sut.scheduleAll()

        let bodies = mockNotificationCenter.addedRequests.map(\.content.body)
        for body in bodies {
            XCTAssertFalse(body.contains("Alice"), "Notification body should not contain name when hideNames is true, got: \(body)")
        }
    }

    func testHideNames_perPersonGrouping_omitsName() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perPerson, hideNames: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(name: "Bob")]

        await sut.scheduleAll()

        let bodies = mockNotificationCenter.addedRequests.map(\.content.body)
        for body in bodies {
            XCTAssertFalse(body.contains("Bob"), "Per-person notification should not contain name when hideNames is true, got: \(body)")
        }
    }

    func testHideNames_multipleOverdue_omitsNames() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(hideNames: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(name: "Carol"), makeOverduePerson(name: "Dave")]

        await sut.scheduleAll()

        let bodies = mockNotificationCenter.addedRequests.map(\.content.body)
        for body in bodies {
            XCTAssertFalse(body.contains("Carol"), "Should not contain Carol, got: \(body)")
            XCTAssertFalse(body.contains("Dave"), "Should not contain Dave, got: \(body)")
        }
    }

    func testHideNames_disabled_includesName() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(grouping: .perPerson, hideNames: false)
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(name: "Eve")]

        await sut.scheduleAll()

        let bodies = mockNotificationCenter.addedRequests.map(\.content.body)
        let hasName = bodies.contains { $0.contains("Eve") }
        XCTAssertTrue(hasName, "Notification should contain name when hideNames is false")
    }

    // MARK: - Birthday Notifications

    private func makePersonWithBirthday(
        name: String = "Alice",
        birthday: Birthday = Birthday(month: 3, day: 15, year: nil),
        birthdayNotificationsEnabled: Bool = true,
        notificationsMuted: Bool = false,
        isPaused: Bool = false,
        snoozedUntil: Date? = nil
    ) -> Person {
        var person = TestFactory.makePerson(
            name: name,
            cadenceId: cadenceId,
            birthdayNotificationsEnabled: birthdayNotificationsEnabled
        )
        person.birthday = birthday
        person.notificationsMuted = notificationsMuted
        person.isPaused = isPaused
        person.snoozedUntil = snoozedUntil
        return person
    }

    func testBirthday_globalDisabled_schedulesNone() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: false)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday()]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertTrue(birthdayRequests.isEmpty, "No birthday notifications when global toggle is off")
    }

    func testBirthday_globalEnabled_schedulesNotification() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let person = makePersonWithBirthday(birthday: Birthday(month: 7, day: 4, year: nil))
        mockPersonRepo.people = [person]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertEqual(birthdayRequests.count, 1)

        let request = try XCTUnwrap(birthdayRequests.first)
        XCTAssertEqual(request.identifier, "\(NotificationIdentifier.birthdayPrefix)\(person.id.uuidString)")

        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertEqual(trigger.dateComponents.month, 7)
        XCTAssertEqual(trigger.dateComponents.day, 4)
        XCTAssertEqual(trigger.dateComponents.hour, 9)
        XCTAssertEqual(trigger.dateComponents.minute, 0)
        XCTAssertTrue(trigger.repeats, "Birthday trigger should repeat yearly")
    }

    func testBirthday_notAuthorized_doesNotSchedule() async {
        for status in [UNAuthorizationStatus.denied, .notDetermined] {
            mockNotificationCenter.status = status
            mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
            seedWeeklyGroup()
            mockPersonRepo.people = [makePersonWithBirthday(birthday: Birthday(month: 7, day: 4, year: nil))]

            await sut.scheduleAll()

            let birthdayRequests = mockNotificationCenter.addedRequests.filter {
                $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
            }
            XCTAssertTrue(birthdayRequests.isEmpty, "No birthdays while status is \(status.rawValue)")
        }
    }

    // MARK: - Feb 29 birthdays (#329/#335)

    private func gregorianDate(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func birthdayRequest(in center: MockUserNotificationCenter) throws -> UNNotificationRequest {
        try XCTUnwrap(center.addedRequests.first { $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix) })
    }

    func testBirthday_feb29_nonLeapYear_observesFeb28_nonRepeating_playfulCopy() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let person = makePersonWithBirthday(name: "Leapling", birthday: Birthday(month: 2, day: 29, year: 2000))
        mockPersonRepo.people = [person]

        // 2026 is not a leap year.
        await sut.scheduleAll(now: gregorianDate(2026, 2, 1))

        let request = try birthdayRequest(in: mockNotificationCenter)
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertEqual(trigger.dateComponents.month, 2)
        XCTAssertEqual(trigger.dateComponents.day, 28, "Feb 29 birthday observes on Feb 28 in a non-leap year")
        XCTAssertFalse(trigger.repeats, "Leap-day birthday uses a one-shot trigger re-armed by scheduleAll()")
        XCTAssertEqual(request.content.title, "Birthday today")
        XCTAssertTrue(
            NotificationScheduler.leapDayBirthdayTemplates.contains { request.content.body == String(format: $0, person.displayName) },
            "Non-leap-year Feb 29 birthday should say today stands in for Feb 29"
        )
    }

    func testBirthday_feb29_leapYear_observesFeb29_standardCopy() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday(name: "Leapling", birthday: Birthday(month: 2, day: 29, year: nil))]

        // 2028 is a leap year.
        await sut.scheduleAll(now: gregorianDate(2028, 2, 1))

        let request = try birthdayRequest(in: mockNotificationCenter)
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertEqual(trigger.dateComponents.month, 2)
        XCTAssertEqual(trigger.dateComponents.day, 29, "In a leap year the birthday fires on the real Feb 29")
        XCTAssertEqual(request.content.title, "Birthday today", "Leap year uses the standard birthday copy")
    }

    func testBirthday_feb29_observedDayAfterConfiguredTime_rollsToNextYear() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday(birthday: Birthday(month: 2, day: 29, year: nil))]

        // Feb 28 2026 (non-leap) at 10:00 — past the 09:00 birthday time, so
        // arming today would be a dead past trigger; it must roll to 2027.
        let now = Calendar.current.date(from: DateComponents(year: 2026, month: 2, day: 28, hour: 10, minute: 0))!
        await sut.scheduleAll(now: now)

        let request = try birthdayRequest(in: mockNotificationCenter)
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertEqual(trigger.dateComponents.year, 2027, "A past observed time today rolls to next year's observed day")
        XCTAssertEqual(trigger.dateComponents.month, 2)
        XCTAssertEqual(trigger.dateComponents.day, 28)
        XCTAssertFalse(trigger.repeats)
    }

    func testBirthday_normalDate_keepsRepeatingTrigger() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday(birthday: Birthday(month: 7, day: 4, year: nil))]

        await sut.scheduleAll(now: gregorianDate(2026, 1, 1))

        let request = try birthdayRequest(in: mockNotificationCenter)
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertTrue(trigger.repeats, "Non-leap-day birthdays still use a yearly repeating trigger")
    }

    func testBirthday_perPersonDisabled_skips() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday(birthdayNotificationsEnabled: false)]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertTrue(birthdayRequests.isEmpty, "Should skip person with birthday notifications disabled")
    }

    func testBirthday_noBirthday_skips() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        var person = TestFactory.makePerson(name: "NoBday", cadenceId: cadenceId)
        person.birthday = nil
        mockPersonRepo.people = [person]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertTrue(birthdayRequests.isEmpty, "Should skip person with no birthday")
    }

    func testBirthday_mutedNotifications_skips() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday(notificationsMuted: true)]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertTrue(birthdayRequests.isEmpty, "Should skip person with muted notifications")
    }

    func testBirthday_snoozed_skipsWhenOverrideOff() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(
            birthdayNotificationsEnabled: true,
            birthdayIgnoreSnoozePause: false
        )
        seedWeeklyGroup()
        let future = Calendar.current.date(byAdding: .day, value: 7, to: Date())!
        mockPersonRepo.people = [makePersonWithBirthday(snoozedUntil: future)]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertTrue(birthdayRequests.isEmpty, "Should skip snoozed person when override is off")
    }

    func testBirthday_snoozed_firesWhenOverrideOn() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(
            birthdayNotificationsEnabled: true,
            birthdayIgnoreSnoozePause: true
        )
        seedWeeklyGroup()
        let future = Calendar.current.date(byAdding: .day, value: 7, to: Date())!
        mockPersonRepo.people = [makePersonWithBirthday(snoozedUntil: future)]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertEqual(birthdayRequests.count, 1, "Should schedule birthday for snoozed person when override is on")
    }

    func testBirthday_paused_firesWhenOverrideOn() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(
            birthdayNotificationsEnabled: true,
            birthdayIgnoreSnoozePause: true
        )
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday(isPaused: true)]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertEqual(birthdayRequests.count, 1, "Should schedule birthday for paused person when override is on")
    }

    func testBirthday_hideNames_omitsPersonName() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(hideNames: true, birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday(name: "SecretPerson")]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        let request = try XCTUnwrap(birthdayRequests.first)
        XCTAssertFalse(request.content.body.contains("SecretPerson"), "Birthday notification should not contain name when hideNames is true")
    }

    func testBirthday_firesIndependentlyOfDailyReminders() async {
        // Daily reminders OFF but birthday notifications ON
        var settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        settings.notificationsEnabled = false
        mockSettingsRepo.settings = settings
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday()]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertEqual(birthdayRequests.count, 1, "Birthday notifications should fire even when daily reminders are off")

        // No daily reminders should be scheduled
        let dailyRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix("daily_")
        }
        XCTAssertTrue(dailyRequests.isEmpty, "Daily reminders should not fire when disabled")
    }

    func testBirthday_correctThreadAndCategory() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday()]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        let request = try XCTUnwrap(birthdayRequests.first)
        XCTAssertEqual(request.content.threadIdentifier, "birthday")
        XCTAssertEqual(request.content.categoryIdentifier, NotificationIdentifier.categoryBirthday)
    }

    func testBirthday_includesPersonId_inUserInfo() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let person = makePersonWithBirthday()
        mockPersonRepo.people = [person]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        let request = try XCTUnwrap(birthdayRequests.first)
        XCTAssertEqual(request.content.userInfo["personId"] as? String, person.id.uuidString)
        XCTAssertEqual(request.content.userInfo["type"] as? String, "person")
        XCTAssertEqual(request.content.userInfo["category"] as? String, "birthday")
    }

    // MARK: - Birthday Grouping

    func testBirthday_twoPeopleSameBirthday_schedulesSingleGroupedNotification() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let alice = makePersonWithBirthday(name: "Alice", birthday: Birthday(month: 6, day: 10, year: nil))
        let bob = makePersonWithBirthday(name: "Bob", birthday: Birthday(month: 6, day: 10, year: nil))
        mockPersonRepo.people = [alice, bob]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertEqual(birthdayRequests.count, 1, "Two people sharing a birthday should produce one grouped notification")
        XCTAssertTrue(birthdayRequests[0].identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix),
                      "Grouped notification should use grouped prefix")
    }

    func testBirthday_twoPeopleSameBirthday_bodyContainsBothNames() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let alice = makePersonWithBirthday(name: "Alice", birthday: Birthday(month: 6, day: 10, year: nil))
        let bob = makePersonWithBirthday(name: "Bob", birthday: Birthday(month: 6, day: 10, year: nil))
        mockPersonRepo.people = [alice, bob]

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        XCTAssertTrue(request.content.body.contains("Alice"), "Combined body should contain Alice")
        XCTAssertTrue(request.content.body.contains("Bob"), "Combined body should contain Bob")
    }

    func testBirthday_threePlusPeopleSameBirthday_schedulesSingleGroupedNotification() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let people = ["Alice", "Bob", "Carol"].map {
            makePersonWithBirthday(name: $0, birthday: Birthday(month: 4, day: 1, year: nil))
        }
        mockPersonRepo.people = people

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertEqual(birthdayRequests.count, 1, "Three people sharing a birthday should produce one grouped notification")
    }

    func testBirthday_threePlusPeopleSameBirthday_bodyShowsOthersCount() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let people = ["Alice", "Bob", "Carol", "Dave"].map {
            makePersonWithBirthday(name: $0, birthday: Birthday(month: 4, day: 1, year: nil))
        }
        mockPersonRepo.people = people

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        // Should mention 2 others (Alice + Bob shown, Carol + Dave = 2 others)
        XCTAssertTrue(request.content.body.contains("2 others"), "Body should mention 2 others for 4-person group")
    }

    func testBirthday_threePeopleSameBirthday_bodySaysOneOther() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = ["Alice", "Bob", "Carol"].map {
            makePersonWithBirthday(name: $0, birthday: Birthday(month: 4, day: 1, year: nil))
        }

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        XCTAssertEqual(request.content.body, "Alice, Bob and 1 other have birthdays today.")
    }

    func testBirthday_differentBirthdays_schedulesPerPersonNotifications() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let alice = makePersonWithBirthday(name: "Alice", birthday: Birthday(month: 3, day: 10, year: nil))
        let bob = makePersonWithBirthday(name: "Bob", birthday: Birthday(month: 5, day: 20, year: nil))
        mockPersonRepo.people = [alice, bob]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertEqual(birthdayRequests.count, 2, "Different birthdays should each get individual notifications")
        // Neither should be grouped
        let groupedRequests = birthdayRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        }
        XCTAssertTrue(groupedRequests.isEmpty, "No grouped notification when birthdays are on different days")
    }

    func testBirthday_grouped_hideNames_omitsAllNames() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(hideNames: true, birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let alice = makePersonWithBirthday(name: "Alice", birthday: Birthday(month: 6, day: 10, year: nil))
        let bob = makePersonWithBirthday(name: "Bob", birthday: Birthday(month: 6, day: 10, year: nil))
        mockPersonRepo.people = [alice, bob]

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        XCTAssertFalse(request.content.body.contains("Alice"), "Hidden-names grouped notification must not contain Alice")
        XCTAssertFalse(request.content.body.contains("Bob"), "Hidden-names grouped notification must not contain Bob")
        XCTAssertTrue(request.content.body.lowercased().contains("birthday") || request.content.body.lowercased().contains("contact"),
                      "Hidden-names body should reference birthdays or contacts generically")
    }

    func testBirthday_grouped_correctTriggerDate() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let alice = makePersonWithBirthday(name: "Alice", birthday: Birthday(month: 8, day: 25, year: nil))
        let bob = makePersonWithBirthday(name: "Bob", birthday: Birthday(month: 8, day: 25, year: nil))
        mockPersonRepo.people = [alice, bob]

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
        XCTAssertEqual(trigger.dateComponents.month, 8)
        XCTAssertEqual(trigger.dateComponents.day, 25)
        XCTAssertEqual(trigger.dateComponents.hour, 9)
        XCTAssertEqual(trigger.dateComponents.minute, 0)
        XCTAssertTrue(trigger.repeats)
    }

    func testBirthday_grouped_userInfoIsHome() async throws {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let alice = makePersonWithBirthday(name: "Alice", birthday: Birthday(month: 6, day: 10, year: nil))
        let bob = makePersonWithBirthday(name: "Bob", birthday: Birthday(month: 6, day: 10, year: nil))
        mockPersonRepo.people = [alice, bob]

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        XCTAssertEqual(request.content.userInfo["type"] as? String, "home")
        XCTAssertEqual(request.content.userInfo["category"] as? String, "birthday")
    }

    func testBirthday_mixedSameDayAndDifferentDay_schedulesCorrectly() async {
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        // Alice + Bob share a birthday → grouped
        let alice = makePersonWithBirthday(name: "Alice", birthday: Birthday(month: 6, day: 10, year: nil))
        let bob = makePersonWithBirthday(name: "Bob", birthday: Birthday(month: 6, day: 10, year: nil))
        // Carol has a different birthday → individual
        let carol = makePersonWithBirthday(name: "Carol", birthday: Birthday(month: 9, day: 5, year: nil))
        mockPersonRepo.people = [alice, bob, carol]

        await sut.scheduleAll()

        let birthdayRequests = mockNotificationCenter.addedRequests.filter {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix)
        }
        XCTAssertEqual(birthdayRequests.count, 2, "Should have 1 grouped + 1 individual = 2 total birthday notifications")

        let grouped = birthdayRequests.filter { $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix) }
        let individual = birthdayRequests.filter { !$0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix) }
        XCTAssertEqual(grouped.count, 1, "One grouped notification for Alice+Bob")
        XCTAssertEqual(individual.count, 1, "One individual notification for Carol")
    }

    func testBirthday_grouped_hasNoCategoryIdentifier() async throws {
        // Grouped birthday notifications must not have a categoryIdentifier, because
        // the BIRTHDAY_REMINDER category includes a "Log Connection" action that
        // requires a personId — which grouped notifications don't have.
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        let alice = makePersonWithBirthday(name: "Alice", birthday: Birthday(month: 6, day: 10, year: nil))
        let bob = makePersonWithBirthday(name: "Bob", birthday: Birthday(month: 6, day: 10, year: nil))
        mockPersonRepo.people = [alice, bob]

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        XCTAssertTrue(request.content.categoryIdentifier.isEmpty,
                      "Grouped birthday notification must not have a categoryIdentifier (no personId to log against)")
    }

    func testBirthday_single_hasCategoryIdentifier() async throws {
        // Single-person birthday notifications retain the category (Log Connection is meaningful)
        mockSettingsRepo.settings = makeSettingsWithNotifications(birthdayNotificationsEnabled: true)
        seedWeeklyGroup()
        mockPersonRepo.people = [makePersonWithBirthday(name: "Alice")]

        await sut.scheduleAll()

        let request = try XCTUnwrap(mockNotificationCenter.addedRequests.first {
            $0.identifier.hasPrefix(NotificationIdentifier.birthdayPrefix) &&
            !$0.identifier.hasPrefix(NotificationIdentifier.birthdayGroupedPrefix)
        })
        XCTAssertEqual(request.content.categoryIdentifier, NotificationIdentifier.categoryBirthday,
                       "Single-person birthday notification should retain categoryIdentifier for Log Connection action")
    }

    // MARK: - Debounced observer coalescing (Issue #311 / E5)

    /// A burst of `.personDidChange` posts within the debounce window should
    /// collapse into a single `scheduleAll()` run. Critically — no post is
    /// allowed to *replace* notifications with stale state: the eventual
    /// scheduleAll always sees the latest repository contents.
    func testScheduleAllDebounced_coalescesBurst_intoSingleScheduleAll() async throws {
        // Short debounce so the test finishes quickly.
        let debounce: TimeInterval = 0.1
        sut = NotificationScheduler(
            settingsRepository: mockSettingsRepo,
            personRepository: mockPersonRepo,
            cadenceRepository: mockCadenceRepo,
            notificationCenter: mockNotificationCenter,
            debounceInterval: debounce
        )
        mockSettingsRepo.settings = makeSettingsWithNotifications()
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(name: "Alice")]

        // Fire a burst of 5 change posts.
        for _ in 0..<5 {
            sut.scheduleAllDebounced()
        }

        // Wait long enough for the debounce window + scheduleAll to finish.
        try await Task.sleep(for: .seconds(debounce * 4))

        // Exactly one removeAll cycle should have run (= one scheduleAll).
        XCTAssertEqual(mockNotificationCenter.removeAllCallCount, 1,
            "5 bursty posts should collapse into 1 scheduleAll() run; got \(mockNotificationCenter.removeAllCallCount)")
        // And the schedule should have produced at least one notification request
        // (the overdue person), proving the debounced run actually executed.
        XCTAssertFalse(mockNotificationCenter.addedRequests.isEmpty,
            "Debounced scheduleAll should still produce notification requests")
    }

    /// Posts that are spaced *farther apart* than the debounce window must
    /// each trigger their own scheduleAll — debouncing must not silently
    /// drop a legitimate reschedule.
    func testScheduleAllDebounced_postsBeyondWindow_eachTriggerScheduleAll() async throws {
        let debounce: TimeInterval = 0.05
        sut = NotificationScheduler(
            settingsRepository: mockSettingsRepo,
            personRepository: mockPersonRepo,
            cadenceRepository: mockCadenceRepo,
            notificationCenter: mockNotificationCenter,
            debounceInterval: debounce
        )
        mockSettingsRepo.settings = makeSettingsWithNotifications()
        seedWeeklyGroup()
        mockPersonRepo.people = [makeOverduePerson(name: "Alice")]

        sut.scheduleAllDebounced()
        // Sleep > debounce window so the first scheduleAll completes.
        try await Task.sleep(for: .seconds(debounce * 4))
        sut.scheduleAllDebounced()
        try await Task.sleep(for: .seconds(debounce * 4))

        XCTAssertEqual(mockNotificationCenter.removeAllCallCount, 2,
            "Two posts separated by > debounce window must each trigger their own scheduleAll()")
    }
}
