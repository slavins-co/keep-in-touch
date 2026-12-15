//
//  LogConnectionActionHandler.swift
//  KeepInTouch
//

import Foundation

/// Reschedules notifications. `NotificationScheduler` conforms; tests inject a recorder.
@MainActor
protocol NotificationRescheduling {
    func rescheduleAll() async
}

extension NotificationScheduler: NotificationRescheduling {
    func rescheduleAll() async { await scheduleAll() }
}

/// Handles the "Log Connection" notification action. The reschedule is awaited
/// here (not left to the debounced `.personDidChange` observer) so the system
/// is told the action finished only after tomorrow's reminder for this person
/// has been cancelled.
@MainActor
struct LogConnectionActionHandler {
    let personRepository: PersonRepository
    let touchEventRepository: TouchEventRepository
    let rescheduler: NotificationRescheduling
    /// The app's wiring. Saves on the view context, which is what the
    /// scheduler reads, so there is no background merge to wait for.
    static func live(stack: CoreDataStack, rescheduler: NotificationRescheduling) -> LogConnectionActionHandler {
        LogConnectionActionHandler(
            personRepository: CoreDataPersonRepository(context: stack.viewContext),
            touchEventRepository: CoreDataTouchEventRepository(context: stack.viewContext),
            rescheduler: rescheduler
        )
    }

    func handle(personId: UUID) async {
        guard let person = personRepository.fetch(id: personId) else { return }

        let now = Date()
        let touch = TouchEvent(
            id: UUID(),
            personId: personId,
            at: now,
            method: .other,
            notes: nil,
            timeOfDay: nil,
            createdAt: now,
            modifiedAt: now
        )

        do {
            try touchEventRepository.save(touch)
            // Same headline rule as in-app and Siri logging: also clears a
            // snooze or custom due date that would bring the reminder back.
            try personRepository.save(BulkLogTouchUseCase.applyTouch(to: person, event: touch, now: now))
        } catch {
            AppLogger.logError(error, category: AppLogger.notifications, context: "LogConnectionActionHandler.handle")
            return
        }

        await rescheduler.rescheduleAll()
        NotificationCenter.default.post(name: .personDidChange, object: personId)
    }
}
