//
//  SiriPeopleObserver.swift
//  KeepInTouch
//
//  Gives Siri the list of people it can recognize in "Open <person>" and "Log
//  connection with <person>". Apple (WWDC23 session 10102): phrases with a
//  person don't work until the app has asked the system to fetch its people
//  once, at first launch, and again after every change.
//

import Foundation

@MainActor
final class SiriPeopleObserver {
    static let shared = SiriPeopleObserver(update: KeepInTouchShortcuts.peopleDidChange)

    /// Added, removed, renamed from Contacts, or shown by nickname or full name.
    private static let changes: [Notification.Name] = [.personDidChange, .contactsDidSync, .settingsDidChange, .dataDidErase]

    private let center: NotificationCenter
    private let delay: Duration
    private let update: () -> Void
    private var observers: [NSObjectProtocol] = []
    private var pending: Task<Void, Never>?

    init(center: NotificationCenter = .default, delay: Duration = .seconds(1), update: @escaping () -> Void) {
        self.center = center
        self.delay = delay
        self.update = update
    }

    func start() {
        guard observers.isEmpty else { return }
        update()
        observers = Self.changes.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateSoon() }
            }
        }
    }

    /// One update for a burst of changes, such as an import.
    private func updateSoon() {
        pending?.cancel()
        pending = Task { [delay, update] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            update()
        }
    }

    isolated deinit {
        observers.forEach(center.removeObserver)
        pending?.cancel()
    }
}
