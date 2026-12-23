//
//  StoreWriteActivity.swift
//  KeepInTouch
//
//  Counts background work that is saving people: imports, sample data, the
//  last contact reset and the Contacts sync, started from any screen. "Erase
//  all data" waits for it, or that work would save its people back into the
//  empty store (#536).
//

import Foundation

@MainActor
final class StoreWriteActivity {
    static let shared = StoreWriteActivity()

    private var running = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    var isBusy: Bool { running > 0 }

    /// Call before reading what the work will save. Pair with `end()`.
    func begin() { running += 1 }

    func end() {
        running -= 1
        guard running == 0 else { return }
        let ready = waiters
        waiters = []
        ready.forEach { $0.resume() }
    }

    /// Returns with nothing running. The caller must not suspend before it
    /// acts on that.
    func waitUntilIdle() async {
        while isBusy {
            await withCheckedContinuation { waiters.append($0) }
        }
    }
}
