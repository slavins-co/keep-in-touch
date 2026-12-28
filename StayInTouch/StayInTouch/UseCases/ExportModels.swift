//
//  ExportModels.swift
//  KeepInTouch
//
//  Shared data structures for import/export services.
//

import Foundation

// MARK: - Export Structs

struct ExportCadence: Codable {
    let id: UUID
    let name: String
    let frequencyDays: Int
    let warningDays: Int
    let colorHex: String?
    let sortOrder: Int
    let isDefault: Bool

    static func from(_ cadence: Cadence) -> ExportCadence {
        ExportCadence(
            id: cadence.id,
            name: cadence.name,
            frequencyDays: cadence.frequencyDays,
            warningDays: cadence.warningDays,
            colorHex: cadence.colorHex,
            sortOrder: cadence.sortOrder,
            isDefault: cadence.isDefault
        )
    }

    /// 1 to 365 days, with a warning shorter than that (I8).
    var hasAllowedValues: Bool {
        (1...365).contains(frequencyDays) && (0..<frequencyDays).contains(warningDays)
    }

    /// The app's frequency of the same name with this file's settings, or nil
    /// when the app's stays as it is: someone edited it here, it is already the
    /// same, or the file has a value the app doesn't allow (I8). Every edit
    /// moves `modifiedAt`, so equal dates mean nobody has edited it (#547).
    func applied(to cadence: Cadence) -> Cadence? {
        guard cadence.modifiedAt == cadence.createdAt, hasAllowedValues else { return nil }
        var updated = cadence
        updated.frequencyDays = frequencyDays
        updated.warningDays = warningDays
        updated.colorHex = colorHex ?? cadence.colorHex
        return updated == cadence ? nil : updated
    }
}

struct ExportGroup: Codable {
    let id: UUID
    let name: String
    let colorHex: String
    let sortOrder: Int

    static func from(_ group: Group) -> ExportGroup {
        ExportGroup(
            id: group.id,
            name: group.name,
            colorHex: group.colorHex,
            sortOrder: group.sortOrder
        )
    }

    /// The same rule as `ExportCadence.applied(to:)`, for a group's color.
    func applied(to group: Group) -> Group? {
        guard group.modifiedAt == group.createdAt, group.colorHex != colorHex else { return nil }
        var updated = group
        updated.colorHex = colorHex
        return updated
    }
}

struct ExportData: Codable {
    let version: Int
    let exportedAt: Date
    let cadences: [ExportCadence]
    let groups: [ExportGroup]
    let people: [ExportPerson]

    private enum CodingKeys: String, CodingKey {
        case version, exportedAt, cadences, groups, tags, people
    }

    init(version: Int, exportedAt: Date, cadences: [ExportCadence], groups: [ExportGroup], people: [ExportPerson]) {
        self.version = version
        self.exportedAt = exportedAt
        self.cadences = cadences
        self.groups = groups
        self.people = people
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        exportedAt = try c.decode(Date.self, forKey: .exportedAt)
        people = try c.decode([ExportPerson].self, forKey: .people)

        // Try new format first ("cadences" + "groups"), fall back to old format ("groups" + "tags")
        if let cad = try? c.decode([ExportCadence].self, forKey: .cadences) {
            cadences = cad
            groups = (try? c.decode([ExportGroup].self, forKey: .groups)) ?? []
        } else {
            // Old format: "groups" key held cadences, "tags" key held groups
            cadences = (try? c.decode([ExportCadence].self, forKey: .groups)) ?? []
            groups = (try? c.decode([ExportGroup].self, forKey: .tags)) ?? []
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(exportedAt, forKey: .exportedAt)
        try c.encode(cadences, forKey: .cadences)
        try c.encode(groups, forKey: .groups)
        try c.encode(people, forKey: .people)
    }
}

struct ExportTouchEvent: Codable {
    let id: UUID
    let at: Date
    let method: String
    let notes: String?
    var timeOfDay: String? = nil

    static func from(_ event: TouchEvent) -> ExportTouchEvent {
        ExportTouchEvent(
            id: event.id,
            at: event.at,
            method: event.method.rawValue,
            notes: event.notes,
            timeOfDay: event.timeOfDay?.rawValue
        )
    }
}

extension ExportTouchEvent {
    /// An unreadable time of day is ignored. If it threw, the person's whole
    /// history would be dropped with it (`ExportPerson.init(from:)`).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        at = try c.decode(Date.self, forKey: .at)
        method = try c.decode(String.self, forKey: .method)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        timeOfDay = try? c.decode(String.self, forKey: .timeOfDay)
    }
}

/// Everything a person has, so that export and import work as a backup (#546).
/// A new field on `Person` belongs here too, or in the spec's list of what
/// stays out: `tasks/plans/2026-12-23-546-spec.md`.
struct ExportPerson: Codable {
    let id: UUID
    var displayName: String
    let cadenceId: UUID?
    let cadenceName: String?
    let groupIds: [UUID]
    let groupNames: [String]
    let lastTouchAt: Date?
    let isPaused: Bool
    let createdAt: Date
    let modifiedAt: Date
    let touchEvents: [ExportTouchEvent]?
    let birthday: String?
    let birthdayNotificationsEnabled: Bool?
    // Added in #546. Files from before it have none of these.
    let nickname: String?
    let nextTouchNotes: String?
    let snoozedUntil: Date?
    let customDueDate: Date?
    let customBreachTime: String?
    let notificationsMuted: Bool?
    let preferredMessenger: String?
    let cadenceAddedAt: Date?

    private enum CodingKeys: String, CodingKey {
        case id, displayName, cadenceId, cadenceName, groupIds, groupNames
        case lastTouchAt, isPaused, createdAt, modifiedAt, touchEvents, birthday, birthdayNotificationsEnabled
        case nickname, nextTouchNotes, snoozedUntil, customDueDate, customBreachTime
        case notificationsMuted, preferredMessenger, cadenceAddedAt
        // Legacy keys for backward compat
        case legacyGroupId = "groupId"
        case legacyGroupName = "groupName"
        case legacyTagIds = "tagIds"
        case legacyTagNames = "tagNames"
    }

    init(id: UUID, displayName: String, cadenceId: UUID?, cadenceName: String?, groupIds: [UUID], groupNames: [String], lastTouchAt: Date?, isPaused: Bool, createdAt: Date, modifiedAt: Date, touchEvents: [ExportTouchEvent]?, birthday: String?, birthdayNotificationsEnabled: Bool?, nickname: String? = nil, nextTouchNotes: String? = nil, snoozedUntil: Date? = nil, customDueDate: Date? = nil, customBreachTime: String? = nil, notificationsMuted: Bool? = nil, preferredMessenger: String? = nil, cadenceAddedAt: Date? = nil) {
        self.id = id; self.displayName = displayName; self.cadenceId = cadenceId; self.cadenceName = cadenceName
        self.groupIds = groupIds; self.groupNames = groupNames; self.lastTouchAt = lastTouchAt; self.isPaused = isPaused
        self.createdAt = createdAt; self.modifiedAt = modifiedAt; self.touchEvents = touchEvents
        self.birthday = birthday; self.birthdayNotificationsEnabled = birthdayNotificationsEnabled
        self.nickname = nickname; self.nextTouchNotes = nextTouchNotes
        self.snoozedUntil = snoozedUntil; self.customDueDate = customDueDate
        self.customBreachTime = customBreachTime; self.notificationsMuted = notificationsMuted
        self.preferredMessenger = preferredMessenger; self.cadenceAddedAt = cadenceAddedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        displayName = try c.decode(String.self, forKey: .displayName)
        cadenceId = (try? c.decode(UUID.self, forKey: .cadenceId)) ?? (try? c.decode(UUID.self, forKey: .legacyGroupId))
        cadenceName = (try? c.decode(String.self, forKey: .cadenceName)) ?? (try? c.decode(String.self, forKey: .legacyGroupName))
        groupIds = (try? c.decode([UUID].self, forKey: .groupIds)) ?? (try? c.decode([UUID].self, forKey: .legacyTagIds)) ?? []
        groupNames = (try? c.decode([String].self, forKey: .groupNames)) ?? (try? c.decode([String].self, forKey: .legacyTagNames)) ?? []
        lastTouchAt = try? c.decode(Date.self, forKey: .lastTouchAt)
        isPaused = (try? c.decode(Bool.self, forKey: .isPaused)) ?? false
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        modifiedAt = try c.decode(Date.self, forKey: .modifiedAt)
        touchEvents = try? c.decode([ExportTouchEvent].self, forKey: .touchEvents)
        birthday = try? c.decode(String.self, forKey: .birthday)
        birthdayNotificationsEnabled = try? c.decode(Bool.self, forKey: .birthdayNotificationsEnabled)
        nickname = try? c.decode(String.self, forKey: .nickname)
        nextTouchNotes = try? c.decode(String.self, forKey: .nextTouchNotes)
        snoozedUntil = try? c.decode(Date.self, forKey: .snoozedUntil)
        customDueDate = try? c.decode(Date.self, forKey: .customDueDate)
        customBreachTime = try? c.decode(String.self, forKey: .customBreachTime)
        notificationsMuted = try? c.decode(Bool.self, forKey: .notificationsMuted)
        preferredMessenger = try? c.decode(String.self, forKey: .preferredMessenger)
        cadenceAddedAt = try? c.decode(Date.self, forKey: .cadenceAddedAt)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(displayName, forKey: .displayName)
        try c.encodeIfPresent(cadenceId, forKey: .cadenceId)
        try c.encodeIfPresent(cadenceName, forKey: .cadenceName)
        try c.encode(groupIds, forKey: .groupIds)
        try c.encode(groupNames, forKey: .groupNames)
        try c.encodeIfPresent(lastTouchAt, forKey: .lastTouchAt)
        try c.encode(isPaused, forKey: .isPaused)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(modifiedAt, forKey: .modifiedAt)
        try c.encodeIfPresent(touchEvents, forKey: .touchEvents)
        try c.encodeIfPresent(birthday, forKey: .birthday)
        try c.encodeIfPresent(birthdayNotificationsEnabled, forKey: .birthdayNotificationsEnabled)
        try c.encodeIfPresent(nickname, forKey: .nickname)
        try c.encodeIfPresent(nextTouchNotes, forKey: .nextTouchNotes)
        try c.encodeIfPresent(snoozedUntil, forKey: .snoozedUntil)
        try c.encodeIfPresent(customDueDate, forKey: .customDueDate)
        try c.encodeIfPresent(customBreachTime, forKey: .customBreachTime)
        try c.encodeIfPresent(notificationsMuted, forKey: .notificationsMuted)
        try c.encodeIfPresent(preferredMessenger, forKey: .preferredMessenger)
        try c.encodeIfPresent(cadenceAddedAt, forKey: .cadenceAddedAt)
    }

    static func from(_ person: Person, cadenceName: String?, groupNames: [String], touchEvents: [TouchEvent]) -> ExportPerson {
        let exportEvents: [ExportTouchEvent]? = touchEvents.isEmpty ? nil : touchEvents.map { ExportTouchEvent.from($0) }
        return ExportPerson(
            id: person.id,
            displayName: person.displayName,
            cadenceId: person.cadenceId,
            cadenceName: cadenceName,
            groupIds: person.groupIds,
            groupNames: groupNames,
            lastTouchAt: person.lastTouchAt,
            isPaused: person.isPaused,
            createdAt: person.createdAt,
            modifiedAt: person.modifiedAt,
            touchEvents: exportEvents,
            birthday: person.birthday?.toJsonString(),
            birthdayNotificationsEnabled: person.birthdayNotificationsEnabled,
            nickname: person.nickname,
            nextTouchNotes: person.nextTouchNotes,
            snoozedUntil: person.snoozedUntil,
            customDueDate: person.customDueDate,
            customBreachTime: person.customBreachTime?.toJsonString(),
            notificationsMuted: person.notificationsMuted,
            preferredMessenger: person.preferredMessenger?.rawValue,
            cadenceAddedAt: person.cadenceAddedAt
        )
    }
}

// MARK: - Reading a person from a file

extension ExportPerson {
    static let standInName = "No name"

    /// Many people can share the stand-in name, so it never identifies anyone.
    var hasStandInName: Bool { displayName == Self.standInName }

    /// Someone added from a card without a name has a history to keep, so they
    /// come back under a stand-in name instead of being skipped (#574).
    var namedForImport: ExportPerson {
        guard displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              touchEvents?.isEmpty == false else { return self }
        var named = self
        named.displayName = Self.standInName
        return named
    }

    /// The last contact with its method and note. The file has only its date;
    /// the rest is in the history, on the newest connection up to that moment.
    /// The two dates differ after "Reset last contact dates", which moves the
    /// date, keeps the method and note, and logs nothing (I19).
    var lastTouch: (at: Date, method: TouchMethod?, notes: String?)? {
        guard let lastTouchAt else { return nil }
        let event = touchEvents?.filter { $0.at <= lastTouchAt }.max { $0.at < $1.at }
        return (lastTouchAt, event.map { TouchMethod(rawValue: $0.method) ?? .other }, event?.notes)
    }

    /// Nil for a time no clock has: the file can be edited by hand.
    var breachTime: LocalTime? {
        guard let time = customBreachTime.flatMap(LocalTime.from(jsonString:)),
              (0...23).contains(time.hour), (0...59).contains(time.minute) else { return nil }
        return time
    }

    var messenger: PreferredMessenger? {
        preferredMessenger.flatMap(PreferredMessenger.init(rawValue:))
    }

    /// Brings this file's data to someone already in the app. It adds what is
    /// missing and never clears a value: files from older versions have fewer
    /// keys, and any backup can be older than what the app has now (#546).
    func fillIn(_ person: inout Person) {
        if let birthday = birthday.flatMap(Birthday.from(jsonString:)) { person.birthday = birthday }
        if let birthdayNotificationsEnabled { person.birthdayNotificationsEnabled = birthdayNotificationsEnabled }

        // The file drops fractions of a second, so the same contact can look up
        // to a second newer in the app.
        let hasNewerContact = (person.lastTouchAt ?? .distantPast)
            .timeIntervalSince(lastTouchAt ?? .distantPast) >= 1
        if !hasNewerContact {
            // A newer connection ends a snooze and a custom due date
            // (`BulkLogTouchUseCase.applyTouch`), so it keeps these out too.
            person.snoozedUntil = person.snoozedUntil ?? snoozedUntil
            person.customDueDate = person.customDueDate ?? customDueDate
        }
        if let lastTouch, lastTouch.at > (person.lastTouchAt ?? .distantPast) {
            person.lastTouchAt = lastTouch.at
            person.lastTouchMethod = lastTouch.method
            person.lastTouchNotes = lastTouch.notes
        }

        person.nickname = person.nickname ?? nickname
        person.nextTouchNotes = person.nextTouchNotes ?? nextTouchNotes
        person.customBreachTime = person.customBreachTime ?? breachTime
        person.preferredMessenger = person.preferredMessenger ?? messenger
        if notificationsMuted == true { person.notificationsMuted = true }
    }
}

// MARK: - Import Structs

struct ImportPreview: Identifiable {
    let id = UUID()
    let newPeople: [ExportPerson]
    let updatedPeople: [ExportPerson]
    let skippedCount: Int
    let touchEventCount: Int
    /// Number of touch events that are genuinely new (not already in the database)
    let newTouchEventCount: Int
    let newCadences: [ExportCadence]
    let newGroups: [ExportGroup]
    let cadenceIdMap: [UUID: UUID]
    let groupIdMap: [UUID: UUID]
    /// Maps export person UUID -> existing tracked Person UUID (auto-matched via address book or name)
    var remappedIds: [UUID: UUID]
    /// Imported people that matched multiple tracked contacts -- user must disambiguate
    let ambiguousPeople: [(export: ExportPerson, candidates: [Person])]
    /// Frequencies and groups the app has by name, never edited here, that take
    /// the file's settings or become the default (#547)
    var updatedCadences: [ExportCadence] = []
    var updatedGroups: [ExportGroup] = []
    /// The frequency the file's owner chose as default, as an ID in this app.
    /// Nil when they never chose one, or when someone chose one here.
    var chosenDefaultId: UUID?

    var totalPeople: Int { newPeople.count + updatedPeople.count + ambiguousPeople.count }
    var isEmpty: Bool { newPeople.isEmpty && updatedPeople.isEmpty && ambiguousPeople.isEmpty && newCadences.isEmpty && newGroups.isEmpty && updatedCadences.isEmpty && updatedGroups.isEmpty }
}

struct ImportResult {
    let importedPeople: [(id: UUID, displayName: String)]
    let totalPeople: Int
    /// Created, or given the file's settings (#547)
    let cadencesCreated: Int
    let groupsCreated: Int
    /// Something in the file wasn't saved, so this isn't a finished import (#575).
    var saveFailed = false

    /// P39: the success haptic plays only when the import wrote something.
    var importedAnything: Bool {
        totalPeople > 0 || cadencesCreated > 0 || groupsCreated > 0
    }
}

struct ContactMatchSummary {
    let matched: Int
    let unmatchedPeople: [(id: UUID, displayName: String)]
    let total: Int
    let matchedNames: [String]
}
