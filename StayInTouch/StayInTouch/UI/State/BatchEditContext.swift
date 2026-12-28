//
//  BatchEditContext.swift
//  KeepInTouch
//

import Foundation

/// State carried between commits in the "Forgot someone?" batch-edit flow
/// (I7). Tapping the toast action re-enters select mode with the prior
/// people pre-selected; the next commit reconciles against `priorEvents`
/// (deleting every one of them, writing fresh events for the final
/// selection). Held by `SelectionCoordinator`, so leaving select mode by
/// any route drops it.
struct BatchEditContext: Equatable {
    /// The events committed in the previous pass, keyed by personId.
    let priorEvents: [UUID: TouchEvent]
    let method: TouchMethod
    let notes: String
    let date: Date
    let timeOfDay: TimeOfDay?
    /// Those people as they were before the batch (#576).
    var priorClocks: [UUID: BulkLogTouchUseCase.Clock] = [:]

    var priorPersonIds: [UUID] { Array(priorEvents.keys) }
    var priorEventIds: [UUID] { priorEvents.values.map(\.id) }

    /// Bundles the just-written events and the form values for the next
    /// round. Nil when nothing was written, so the caller can skip the
    /// "Forgot someone?" action.
    static func make(
        from events: [TouchEvent],
        method: TouchMethod,
        notes: String?,
        date: Date,
        timeOfDay: TimeOfDay?,
        clocksBefore: [UUID: BulkLogTouchUseCase.Clock] = [:]
    ) -> BatchEditContext? {
        guard !events.isEmpty else { return nil }
        var priorEvents: [UUID: TouchEvent] = [:]
        for event in events {
            priorEvents[event.personId] = event
        }
        return BatchEditContext(
            priorEvents: priorEvents,
            method: method,
            notes: notes ?? "",
            date: date,
            timeOfDay: timeOfDay,
            priorClocks: clocksBefore
        )
    }
}
