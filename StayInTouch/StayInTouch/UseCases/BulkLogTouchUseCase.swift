//
//  BulkLogTouchUseCase.swift
//  KeepInTouch
//

import Foundation

/// Writes one `TouchEvent` per selected person for a shared group hangout
/// and updates each person's denormalized `lastTouch*` headline fields
/// only when the new event is the newest one on record (the "newest wins"
/// rule). A back-dated group dinner still appears in every person's
/// timeline; it just doesn't bump someone's headline past a more recent
/// solo touch.
struct BulkLogTouchUseCase {
    /// What a log can change about a person, copied before it is made. History
    /// holds no reset, snooze or reminder date, so taking the log back needs
    /// this to give them back (#576).
    struct Clock: Equatable {
        let lastTouchAt: Date?
        let lastTouchMethod: TouchMethod?
        let lastTouchNotes: String?
        let snoozedUntil: Date?
        let customDueDate: Date?
        /// The entry `lastTouchAt` came from; nil after a reset.
        let touchID: UUID?

        init(_ person: Person, newest: TouchEvent?) {
            lastTouchAt = person.lastTouchAt
            lastTouchMethod = person.lastTouchMethod
            lastTouchNotes = person.lastTouchNotes
            snoozedUntil = person.snoozedUntil
            customDueDate = person.customDueDate
            touchID = newest?.at == person.lastTouchAt ? newest?.id : nil
        }
    }

    struct Result: Equatable {
        /// Events actually persisted by the operation. The caller stashes
        /// these on the `BatchEditContext` so a subsequent reconcile knows
        /// which prior events to delete.
        let writtenEvents: [TouchEvent]
        let peopleUpdated: Int
        let skippedPersonIds: [UUID]
        /// Everyone logged, as they were before (`Clock`).
        let clocksBefore: [UUID: Clock]

        var touchEventsWritten: Int { writtenEvents.count }
    }

    /// Result of a reconcile (wipe-and-rewrite) pass: how many net events
    /// were added versus removed from the prior batch, plus the new
    /// `writtenEvents` so the caller can stash them on a fresh
    /// `BatchEditContext` for the next round.
    struct ReconcileResult: Equatable {
        let writtenEvents: [TouchEvent]
        let added: Int
        let removed: Int
        let skippedPersonIds: [UUID]
        /// Everyone in the new batch, as they were before either pass.
        let clocksBefore: [UUID: Clock]
    }

    enum Error: Swift.Error, Equatable {
        case batchSaveFailed
        case personUpdateFailed
    }

    private let personRepository: PersonRepository
    private let touchEventRepository: TouchEventRepository

    init(personRepository: PersonRepository, touchEventRepository: TouchEventRepository) {
        self.personRepository = personRepository
        self.touchEventRepository = touchEventRepository
    }

    /// Logs the same touch (method / date / notes / timeOfDay) for every
    /// person in `personIds`. Persons that no longer exist are skipped
    /// and returned in `skippedPersonIds`.
    ///
    /// Two-step commit:
    /// 1. `batchSave` all TouchEvents (atomic per Core Data save).
    /// 2. Update each Person's denormalized fields under the newest-wins
    ///    rule, then `batchSave` Persons. On step-2 failure, written
    ///    TouchEvents are rolled back so the caller can retry from a
    ///    clean state.
    @discardableResult
    func execute(
        personIds: [UUID],
        method: TouchMethod,
        notes: String?,
        date: Date,
        timeOfDay: TimeOfDay? = nil,
        now: Date = Date()
    ) throws -> Result {
        var touchEvents: [TouchEvent] = []
        var personUpdates: [Person] = []
        var skipped: [UUID] = []
        var clocksBefore: [UUID: Clock] = [:]

        for personId in personIds {
            guard let person = personRepository.fetch(id: personId) else {
                skipped.append(personId)
                continue
            }
            let event = TouchEvent(
                id: UUID(),
                personId: personId,
                at: date,
                method: method,
                notes: notes,
                timeOfDay: timeOfDay,
                createdAt: now,
                modifiedAt: now
            )
            touchEvents.append(event)
            clocksBefore[personId] = Clock(person, newest: touchEventRepository.fetchMostRecent(for: personId))
            personUpdates.append(Self.applyTouch(to: person, event: event, now: now))
        }

        guard !touchEvents.isEmpty else {
            return Result(writtenEvents: [], peopleUpdated: 0, skippedPersonIds: skipped, clocksBefore: [:])
        }

        do {
            try touchEventRepository.batchSave(touchEvents)
        } catch {
            AppLogger.logError(error, category: AppLogger.repository, context: "BulkLogTouchUseCase.batchSaveEvents")
            throw Error.batchSaveFailed
        }

        do {
            try personRepository.batchSave(personUpdates)
        } catch {
            AppLogger.logError(error, category: AppLogger.repository, context: "BulkLogTouchUseCase.batchSavePersons")
            // Rollback the events so caller can retry from a clean state.
            for event in touchEvents {
                try? touchEventRepository.delete(id: event.id)
            }
            throw Error.personUpdateFailed
        }

        WidgetRefresher.reloadAllTimelines()
        return Result(
            writtenEvents: touchEvents,
            peopleUpdated: personUpdates.count,
            skippedPersonIds: skipped,
            clocksBefore: clocksBefore
        )
    }

    /// Wipe-and-rewrite reconcile of a previously-committed batch. Used
    /// by the "Forgot someone?" / batch-edit flow.
    ///
    /// Semantics:
    /// 1. Delete every event in `priorEventIds` (these are the events
    ///    written by the prior pass we're now editing).
    /// 2. Write a fresh `TouchEvent` for every person in `finalPersonIds`
    ///    using the current form values (`method` / `date` / `notes` /
    ///    `timeOfDay`).
    /// 3. For everyone in the prior batch, take the prior log back
    ///    (`takeBack`, with `priorClocks`). Then log everyone in the final
    ///    batch like any other log (`applyTouch`), so someone added here
    ///    loses their snooze and reminder date too (#576). One chosen
    ///    since the prior log stays.
    ///
    /// People whose record no longer exists are dropped from the rewrite
    /// (returned in `skippedPersonIds`); their prior events are still
    /// deleted.
    @discardableResult
    func reconcile(
        priorEventIds: [UUID],
        priorPersonIds: [UUID],
        priorClocks: [UUID: Clock] = [:],
        finalPersonIds: [UUID],
        method: TouchMethod,
        notes: String?,
        date: Date,
        timeOfDay: TimeOfDay? = nil,
        now: Date = Date()
    ) throws -> ReconcileResult {
        // 1. SNAPSHOT prior events before deleting. If step 2 fails we
        // restore via `batchSave(snapshot)` so the user doesn't lose
        // their prior batch on a transient Core Data error.
        let snapshot: [TouchEvent] = priorEventIds.compactMap {
            touchEventRepository.fetch(id: $0)
        }
        for id in priorEventIds {
            try? touchEventRepository.delete(id: id)
        }

        // 2. Write fresh events for final people who still exist.
        var writtenEvents: [TouchEvent] = []
        var skipped: [UUID] = []
        for personId in finalPersonIds {
            guard personRepository.fetch(id: personId) != nil else {
                skipped.append(personId)
                continue
            }
            let event = TouchEvent(
                id: UUID(),
                personId: personId,
                at: date,
                method: method,
                notes: notes,
                timeOfDay: timeOfDay,
                createdAt: now,
                modifiedAt: now
            )
            writtenEvents.append(event)
        }
        if !writtenEvents.isEmpty {
            do {
                try touchEventRepository.batchSave(writtenEvents)
            } catch {
                AppLogger.logError(error, category: AppLogger.repository, context: "BulkLogTouchUseCase.reconcile.batchSave")
                // Rollback: re-save the snapshot we deleted in step 1.
                // Best-effort — if this also fails we have lost data,
                // but at least we log loudly so the failure is visible.
                if !snapshot.isEmpty {
                    do {
                        try touchEventRepository.batchSave(snapshot)
                    } catch let rollbackError {
                        AppLogger.logError(rollbackError, category: AppLogger.repository, context: "BulkLogTouchUseCase.reconcile.rollback.batchSave — DATA LOSS: \(snapshot.count) prior events not restored")
                    }
                }
                throw Error.batchSaveFailed
            }
        }

        // 3. Take the prior log back, then make the new one. The events
        // written in step 2 stay out of the first half.
        let affected = Set(priorPersonIds).union(finalPersonIds)
        let priorEvents = Dictionary(snapshot.map { ($0.personId, $0) }, uniquingKeysWith: { first, _ in first })
        let newEvents = Dictionary(writtenEvents.map { ($0.personId, $0) }, uniquingKeysWith: { first, _ in first })
        var clocksBefore: [UUID: Clock] = [:]
        var personUpdates: [Person] = []
        for personId in affected {
            guard let current = personRepository.fetch(id: personId) else { continue }
            var person = current
            let newEvent = newEvents[personId]
            let remaining = touchEventRepository.fetchAll(for: personId).filter { $0.id != newEvent?.id }
            var showsPriorLog = false
            if let priorEvent = priorEvents[personId] {
                showsPriorLog = current.lastTouchAt == priorEvent.at
                person = Self.takeBack(
                    priorEvent, from: person, before: priorClocks[personId], remaining: remaining, now: now
                )
            }
            if let newEvent {
                clocksBefore[personId] = Clock(person, newest: remaining.max { $0.at < $1.at })
                person = Self.applyTouch(to: person, event: newEvent, now: now)
                if showsPriorLog {
                    // The prior log cleared both, so either one here was
                    // chosen after it, and logging it again keeps that.
                    person.snoozedUntil = current.snoozedUntil ?? person.snoozedUntil
                    person.customDueDate = current.customDueDate ?? person.customDueDate
                }
            }
            personUpdates.append(person)
        }
        if !personUpdates.isEmpty {
            do {
                try personRepository.batchSave(personUpdates)
            } catch {
                AppLogger.logError(error, category: AppLogger.repository, context: "BulkLogTouchUseCase.reconcile.batchSavePersons")
                // Put the prior events back, so a retry has them to take
                // back and doesn't log everyone twice.
                for event in writtenEvents {
                    try? touchEventRepository.delete(id: event.id)
                }
                do {
                    try touchEventRepository.batchSave(snapshot)
                } catch let rollbackError {
                    AppLogger.logError(rollbackError, category: AppLogger.repository, context: "BulkLogTouchUseCase.reconcile.rollback.batchSavePersons — DATA LOSS: \(snapshot.count) prior events not restored")
                }
                throw Error.personUpdateFailed
            }
        }

        WidgetRefresher.reloadAllTimelines()

        let unchangedCount = Set(priorPersonIds).intersection(finalPersonIds).count
        return ReconcileResult(
            writtenEvents: writtenEvents,
            added: writtenEvents.count - unchangedCount,
            removed: priorEventIds.count - unchangedCount,
            skippedPersonIds: skipped,
            clocksBefore: clocksBefore
        )
    }

    /// Newest-wins update of a person's denormalized `lastTouch*` fields.
    /// Exposed `static` so the single-touch path can adopt the same rule
    /// without duplicating it.
    ///
    /// Rule: only overwrite `lastTouch*` when the new event is at least
    /// as recent as the current `lastTouchAt` (treating `nil` as
    /// `.distantPast`). `snoozedUntil` and `customDueDate` are cleared
    /// only when the headline actually changes — back-dated touches
    /// shouldn't silently wipe a future snooze/due-date the user set.
    static func applyTouch(to person: Person, event: TouchEvent, now: Date) -> Person {
        var updated = person
        let existing = person.lastTouchAt ?? .distantPast
        if event.at >= existing {
            updated.lastTouchAt = event.at
            updated.lastTouchMethod = event.method
            updated.lastTouchNotes = event.notes
            updated.snoozedUntil = nil
            updated.customDueDate = nil
        }
        updated.modifiedAt = now
        return updated
    }

    /// Undoes a log whose event has just been deleted. While the clock still
    /// shows that log, `before` goes back, except where a snooze or reminder
    /// date was chosen since. Changes to the history since count too: the entry
    /// behind `before` may be edited or gone, and a back-dated one may be newer
    /// than it. Without a copy, or once something else moved the clock, this is
    /// a plain delete.
    static func takeBack(
        _ event: TouchEvent, from person: Person, before: Clock?, remaining: [TouchEvent], now: Date
    ) -> Person {
        guard let before, person.lastTouchAt == event.at else {
            return removing(event, from: person, remaining: remaining, now: now)
        }
        var updated = person
        updated.lastTouchAt = before.lastTouchAt
        updated.lastTouchMethod = before.lastTouchMethod
        updated.lastTouchNotes = before.lastTouchNotes
        updated.snoozedUntil = before.snoozedUntil
        updated.customDueDate = before.customDueDate
        if let touchID = before.touchID {
            if let touch = remaining.first(where: { $0.id == touchID }) {
                updated.lastTouchMethod = touch.method
                updated.lastTouchNotes = touch.notes
            } else {
                updated = recomputeLastTouch(for: updated, from: remaining, now: now)
            }
        }
        for later in remaining.filter({ $0.createdAt > event.createdAt }).sorted(by: { $0.createdAt < $1.createdAt }) {
            updated = applyTouch(to: updated, event: later, now: now)
        }
        updated.snoozedUntil = person.snoozedUntil ?? updated.snoozedUntil
        updated.customDueDate = person.customDueDate ?? updated.customDueDate
        updated.modifiedAt = now
        return updated
    }

    /// The person after one event is deleted. An event that didn't set the
    /// clock can't move it: a reset has no event of its own, and a rebuild
    /// from history would throw it away (#576). A reset keeps the method and
    /// notes of an earlier event, so those go when that event does.
    static func removing(
        _ event: TouchEvent, from person: Person, remaining: [TouchEvent], now: Date
    ) -> Person {
        if let lastTouchAt = person.lastTouchAt, lastTouchAt != event.at {
            var updated = person
            let newest = remaining.max { $0.at < $1.at }
            if person.lastTouchMethod == event.method, person.lastTouchNotes == event.notes,
               !remaining.contains(where: { $0.method == event.method && $0.notes == event.notes }) {
                updated.lastTouchMethod = newest?.method
                updated.lastTouchNotes = newest?.notes
            }
            updated.modifiedAt = now
            return updated
        }
        return recomputeLastTouch(for: person, from: remaining, now: now)
    }

    /// Pure helper: returns a copy of `person` with denormalized
    /// `lastTouch*` headline fields set from the newest event in
    /// `events`, or cleared to nil if `events` is empty.
    ///
    /// Reached through `removing`, when the deleted event set the clock.
    /// Sorts internally — caller doesn't have to pass a
    /// pre-sorted array. Does not touch `snoozedUntil` or
    /// `customDueDate`.
    static func recomputeLastTouch(for person: Person, from events: [TouchEvent], now: Date) -> Person {
        var updated = person
        if let latest = events.max(by: { $0.at < $1.at }) {
            updated.lastTouchAt = latest.at
            updated.lastTouchMethod = latest.method
            updated.lastTouchNotes = latest.notes
        } else {
            updated.lastTouchAt = nil
            updated.lastTouchMethod = nil
            updated.lastTouchNotes = nil
        }
        updated.modifiedAt = now
        return updated
    }
}
