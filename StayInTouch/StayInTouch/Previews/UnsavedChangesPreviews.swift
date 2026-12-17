//
//  UnsavedChangesPreviews.swift
//  KeepInTouch
//
//  P16 (#472): Cancel on a changed form asks Discard changes or Keep editing.
//  Index 0: the log sheet with notes typed. Index 1: a batch edit.
//

#if DEBUG
import SwiftUI

// P16: Cancel on a changed form asks first.
#Preview("Home, P16 log sheet, notes typed, discard dialog") {
    PreviewHost { _ in
        LogTouchModal(
            person: PreviewStore.kateDetail().0,
            typedNotes: "Coffee at the usual place, talked about the move",
            confirmingDiscard: true
        ) { _, _, _, _ in true }
    }
}

#Preview("Home, P16 batch edit, discard dialog") {
    PreviewHost(pro: true) { context in
        BulkLogTouchModal(
            people: Array(context.dependencies.personRepository.fetchTracked(includePaused: true).prefix(3)),
            initialMethod: .call,
            initialNotes: "Lodge dinner, everyone showed up",
            initialTimeOfDay: .evening,
            isBatchEdit: true,
            typedNotes: "Lodge dinner, everyone showed up. Dessert at Sal's after",
            confirmingDiscard: true,
            onSave: { _, _, _, _, _ in true },
            onRemove: { _ in }
        )
    }
}
#endif
