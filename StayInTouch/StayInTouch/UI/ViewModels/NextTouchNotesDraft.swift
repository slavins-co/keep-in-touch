//
//  NextTouchNotesDraft.swift
//  KeepInTouch
//
//  Debounced save for "Notes for next time" (#407). The field used to save
//  only when it lost focus, so text typed just before the detail sheet was
//  swiped away was lost. Each edit now restarts a short timer; the card also
//  calls `flush()` when it disappears or the app leaves the foreground, so a
//  pending draft is never dropped.
//

import Combine
import Foundation

@MainActor
final class NextTouchNotesDraft: ObservableObject {
    static let defaultDelay: Duration = .milliseconds(500)

    private let delay: Duration
    private let save: @MainActor (String) -> Void
    private var pendingText: String?
    private var saveTask: Task<Void, Never>?

    init(delay: Duration = NextTouchNotesDraft.defaultDelay, save: @escaping @MainActor (String) -> Void) {
        self.delay = delay
        self.save = save
    }

    /// Records the latest text and restarts the debounce timer.
    func update(_ text: String) {
        pendingText = text
        saveTask?.cancel()
        saveTask = Task { [weak self, delay] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.flush()
        }
    }

    /// Saves the pending text now, if there is any.
    func flush() {
        saveTask?.cancel()
        saveTask = nil
        guard let text = pendingText else { return }
        pendingText = nil
        save(text)
    }
}
