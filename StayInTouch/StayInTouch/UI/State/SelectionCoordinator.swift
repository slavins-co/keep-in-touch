//
//  SelectionCoordinator.swift
//  KeepInTouch
//

import Combine
import Foundation
import SwiftUI

/// Shared multi-select state that powers bulk-log touch and any future
/// bulk action (pause, tag, delete). Lives at MainTabView so the same
/// instance is observed by both Home and Contacts tabs — entering select
/// mode on one tab carries selection across to the other.
@MainActor
final class SelectionCoordinator: ObservableObject {
    enum Origin: String {
        case home
        case people
    }

    /// Only `enter`, `enterBatchEdit` and `exit` change it, so every way
    /// out of select mode goes through `exit()` and drops `batchEdit` (I7).
    @Published private(set) var isSelectMode: Bool = false
    @Published var selection: Set<UUID> = []
    @Published private(set) var origin: Origin = .home
    /// Set while "Forgot someone?" edits the last batch (I7).
    @Published private(set) var batchEdit: BatchEditContext?

    var isEditingBatch: Bool { batchEdit != nil }

    /// True when commit ("Log a connection (N)") should be enabled.
    var hasSelection: Bool { !selection.isEmpty }
    var count: Int { selection.count }

    func enter(origin: Origin, preselect: UUID? = nil) {
        let wasIdle = !isSelectMode
        self.origin = origin
        isSelectMode = true
        if let preselect {
            // The selection haptic covers this tap (P39: no doubling).
            selection = [preselect]
        } else if wasIdle {
            selection = []
        }
    }

    /// "Forgot someone?": re-enters select mode on the same tab with the
    /// last batch's people pre-selected; the next commit reconciles it.
    func enterBatchEdit(_ context: BatchEditContext) {
        batchEdit = context
        isSelectMode = true
        selection = Set(context.priorPersonIds)
    }

    /// The one way out of select mode: Done on either tab and the
    /// post-commit cleanup. Drops any batch-edit context with it (I7).
    func exit() {
        isSelectMode = false
        selection = []
        batchEdit = nil
    }

    func toggle(_ id: UUID) {
        if selection.contains(id) {
            selection.remove(id)
        } else {
            selection.insert(id)
        }
    }

    /// P39: select taps on both tabs give one `.selection` haptic, played by
    /// `MainTabView` on any change to `selection` while selecting. Leaving
    /// select mode clears the set silently.
    static func firesSelectionHaptic(isSelectMode: Bool) -> Bool {
        isSelectMode
    }

    func contains(_ id: UUID) -> Bool { selection.contains(id) }

    func setSelection(_ ids: [UUID]) {
        selection = Set(ids)
    }

    /// Replace selection with a recent group and emit the analytics
    /// signal. Single seam so the event can't drift across surfaces.
    func chooseRecentGroup(_ ids: [UUID]) {
        setSelection(ids)
        AnalyticsService.track("recent_group.reused")
    }

    func remove(_ id: UUID) {
        selection.remove(id)
    }
}
