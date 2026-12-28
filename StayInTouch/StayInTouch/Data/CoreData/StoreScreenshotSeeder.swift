//
//  StoreScreenshotSeeder.swift
//  KeepInTouch
//
//  App Store screenshots (#65): the app's own sample people with fixed dates,
//  notes and history, so every retake looks the same. DEBUG simulator builds
//  launched with `-storeScreenshots` only; `scripts/store-screenshots/shoot.sh`
//  passes it. Everyone here is invented.
//

#if DEBUG && targetEnvironment(simulator)
import Contacts
import CoreData
import Foundation

enum StoreScreenshotSeeder {
    static let launchArgument = "-storeScreenshots"

    private struct Spec {
        let cadence: String
        let daysSince: Int
        let method: TouchMethod
        let group: String
    }

    /// Sample people by name (`DemoDataSeeder.demoNames`), plus Sarah, whom
    /// the approved Siri caption names.
    private static let specs: [(name: String, spec: Spec)] = [
        ("Sarah Collins", Spec(cadence: "Bi-Weekly", daysSince: 14, method: .text, group: "Friend")),
        ("Grace Adams", Spec(cadence: "Monthly", daysSince: 30, method: .call, group: "Family")),
        ("Liam Carter", Spec(cadence: "Weekly", daysSince: 7, method: .call, group: "Friend")),
        ("Ethan Rivera", Spec(cadence: "Bi-Weekly", daysSince: 13, method: .irl, group: "Friend")),
        ("Mia Nguyen", Spec(cadence: "Monthly", daysSince: 27, method: .text, group: "Work")),
        ("Jack Nelson", Spec(cadence: "Bi-Weekly", daysSince: 10, method: .facetime, group: "Family")),
        ("Ava Brooks", Spec(cadence: "Weekly", daysSince: 2, method: .call, group: "Family")),
        ("Lucas Reed", Spec(cadence: "Bi-Weekly", daysSince: 8, method: .text, group: "Friend")),
        ("Evelyn Lewis", Spec(cadence: "Bi-Weekly", daysSince: 6, method: .irl, group: "Friend")),
        ("Noah Patel", Spec(cadence: "Bi-Weekly", daysSince: 4, method: .text, group: "Friend")),
        ("Luna Green", Spec(cadence: "Bi-Weekly", daysSince: 2, method: .facetime, group: "Family")),
        ("Amelia Scott", Spec(cadence: "Weekly", daysSince: 1, method: .text, group: "Friend")),
        ("Charlotte King", Spec(cadence: "Weekly", daysSince: 1, method: .irl, group: "Family")),
        ("Henry Baker", Spec(cadence: "Monthly", daysSince: 21, method: .text, group: "Friend")),
        ("Logan Clark", Spec(cadence: "Monthly", daysSince: 18, method: .irl, group: "Work")),
        ("James Allen", Spec(cadence: "Monthly", daysSince: 15, method: .call, group: "Mentor")),
        ("Sophia Kim", Spec(cadence: "Monthly", daysSince: 12, method: .text, group: "Friend")),
        ("Mason Lee", Spec(cadence: "Monthly", daysSince: 9, method: .call, group: "Friend")),
        ("Oliver Turner", Spec(cadence: "Monthly", daysSince: 6, method: .irl, group: "Friend")),
        ("Elijah Walker", Spec(cadence: "Monthly", daysSince: 3, method: .text, group: "Work")),
        ("Penelope Hill", Spec(cadence: "Quarterly", daysSince: 70, method: .email, group: "Mentor")),
        ("Aria Hall", Spec(cadence: "Quarterly", daysSince: 61, method: .text, group: "Friend")),
        ("Isabella Moore", Spec(cadence: "Quarterly", daysSince: 40, method: .call, group: "Work")),
        ("Benjamin Wright", Spec(cadence: "Quarterly", daysSince: 33, method: .email, group: "Work")),
        ("Harper Young", Spec(cadence: "Quarterly", daysSince: 22, method: .irl, group: "Friend")),
        ("Chloe Mitchell", Spec(cadence: "Quarterly", daysSince: 12, method: .text, group: "Friend")),
    ]

    private static let birthdayInDays = ["Mia Nguyen": 3, "Noah Patel": 6]

    private static let heroName = "Sarah Collins"
    private static let heroNextNote = "Ask how the new job is going, and if they found a place yet."
    private static let heroHistory: [(daysAgo: Int, method: TouchMethod, time: TimeOfDay?, note: String?)] = [
        (14, .text, .evening, "Got the job! Starts Monday."),
        (31, .call, nil, "Long catch-up about the move."),
        (46, .irl, .morning, "Coffee and a walk by the water."),
        (60, .text, nil, "Sent the pasta recipe."),
        (75, .call, .evening, "Planning a trip for the spring."),
    ]

    /// Reseeds on every launch that asks for it. A store holding anyone but
    /// these people is left alone.
    static func runIfRequested(stack: CoreDataStack, arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(launchArgument) else { return }
        // Widgets skip sample people, so the run that fills the App Group
        // store for the widget and Shortcuts saves them as ordinary ones.
        let isSharedStore = !arguments.contains(CoreDataStack.uiTestingArgument)
        let deps = AppDependencies(context: stack.viewContext)
        let names = Set(specs.map(\.name))
        let existing = deps.personRepository.fetchAll()
        guard existing.allSatisfy({ names.contains($0.displayName) }) else { return }
        do {
            for person in existing {
                for event in deps.touchEventRepository.fetchAll(for: person.id) {
                    try deps.touchEventRepository.delete(id: event.id)
                }
                try deps.personRepository.delete(id: person.id)
            }
            DemoDataSeeder(context: stack.viewContext).seedIfNeeded()
            try applySpecs(deps, isDemoData: !isSharedStore)
            try applySettings(deps, isSharedStore: isSharedStore)
        } catch {
            AppLogger.logError(error, category: AppLogger.coreData, context: "StoreScreenshotSeeder")
        }
    }

    private static func applySpecs(_ deps: AppDependencies, isDemoData: Bool) throws {
        let cadences = deps.cadenceRepository.fetchAll()
        let groups = deps.groupRepository.fetchAll()
        let seeded = deps.personRepository.fetchAll()
        guard let template = seeded.first else { return }
        let now = Date()

        for (index, entry) in specs.enumerated() {
            let isHero = entry.name == heroName
            let history = isHero ? heroHistory : routineHistory(for: entry.spec, index: index)
            // Only the person the sample list lacks is built here.
            var person = seeded.first { $0.displayName == entry.name } ?? Person(
                identity: Person.Identity(
                    id: UUID(),
                    displayName: entry.name,
                    initials: InitialsBuilder.initials(for: entry.name),
                    avatarColor: template.avatarColor
                ),
                cadenceId: template.cadenceId,
                groupIds: [],
                isPaused: false,
                isTracked: true,
                notifications: Person.NotificationConfig(notificationsMuted: false, birthdayNotificationsEnabled: true),
                metadata: Person.Metadata(contactUnavailable: false, isDemoData: isDemoData, createdAt: now, modifiedAt: now, sortOrder: index)
            )
            person.cadenceId = cadences.first { $0.name == entry.spec.cadence }?.id ?? person.cadenceId
            person.groupIds = groups.filter { $0.name == entry.spec.group }.map(\.id)
            person.avatarColor = AvatarColors.palette[index % AvatarColors.palette.count]
            person.lastTouchAt = date(daysAgo: entry.spec.daysSince, now: now)
            person.lastTouchMethod = entry.spec.method
            person.lastTouchNotes = history.first?.note
            person.sortOrder = index
            person.isDemoData = isDemoData
            if isHero {
                person.nextTouchNotes = heroNextNote
                person.birthday = Birthday(month: 5, day: 12, year: nil)
                person.cnIdentifier = contactIdentifier(named: entry.name)
            }
            // The birthday widget's rows, always a few days ahead.
            if let days = birthdayInDays[entry.name], let day = Calendar.current.date(byAdding: .day, value: days, to: now) {
                let parts = Calendar.current.dateComponents([.month, .day], from: day)
                person.birthday = Birthday(month: parts.month ?? 1, day: parts.day ?? 1, year: nil)
            }
            try deps.personRepository.save(person)

            for touch in history {
                let at = date(daysAgo: touch.daysAgo, now: now)
                try deps.touchEventRepository.save(TouchEvent(
                    id: UUID(), personId: person.id, at: at, method: touch.method, notes: touch.note,
                    timeOfDay: touch.time, createdAt: at, modifiedAt: at
                ))
            }
        }
    }

    /// Ninety days of touches near the person's rhythm, for Stats.
    private static func routineHistory(
        for spec: Spec, index: Int
    ) -> [(daysAgo: Int, method: TouchMethod, time: TimeOfDay?, note: String?)] {
        let interval = ["Weekly": 7, "Bi-Weekly": 14, "Monthly": 26, "Quarterly": 80][spec.cadence] ?? 30
        let methods: [TouchMethod] = [.text, .call, .irl, .text, .facetime, .call]
        return stride(from: spec.daysSince, through: 89, by: interval).enumerated().map { step, daysAgo in
            (daysAgo, step == 0 ? spec.method : methods[(index + step) % methods.count], nil, nil)
        }
    }

    /// Onboarded, with sample data on. Pro through the grandfather flag, since
    /// Stats is a Pro screen. No analytics from a screenshot run.
    private static func applySettings(_ deps: AppDependencies, isSharedStore: Bool) throws {
        guard var settings = deps.settingsRepository.fetch() else { return }
        settings.onboardingCompleted = true
        settings.demoModeEnabled = !isSharedStore
        settings.isGrandfathered = true
        settings.proStatusEvaluated = true
        settings.theme = .light
        // Under `-uiTesting` nothing is sent whatever this says, and the Data &
        // privacy screen should show the real default.
        if isSharedStore {
            settings.analyticsEnabled = false
        }
        try deps.settingsRepository.save(settings)
    }

    private static func date(daysAgo: Int, now: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: -daysAgo, to: now) ?? now
    }

    /// The invented contact card the script adds, so quick actions are live.
    private static func contactIdentifier(named name: String) -> String? {
        guard CNContactStore.authorizationStatus(for: .contacts) == .authorized else { return nil }
        let matches = try? CNContactStore().unifiedContacts(
            matching: CNContact.predicateForContacts(matchingName: name),
            keysToFetch: [CNContactIdentifierKey as CNKeyDescriptor]
        )
        return matches?.first?.identifier
    }
}
#endif
