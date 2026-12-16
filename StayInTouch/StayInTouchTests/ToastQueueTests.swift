//
//  ToastQueueTests.swift
//  StayInTouchTests
//
//  #452 (P7): one queue for success, Undo and error toasts. A new toast
//  replaces a plain one; a toast with an action is never replaced during
//  its window, and whatever arrives then waits for it to end.
//

import XCTest
@testable import StayInTouch

final class ToastQueueTests: XCTestCase {
    private func plain(_ message: String = "Logged a connection with Kate") -> Toast {
        Toast(kind: .success, message: message)
    }

    private func undo(_ message: String = "Removed Kate Bell") -> Toast {
        Toast(kind: .success, message: message, actionTitle: "Undo")
    }

    private func error(_ message: String = "Couldn't save changes. Please try again.") -> Toast {
        Toast(kind: .error, message: message)
    }

    func test_firstToast_showsAtOnce() {
        var queue = ToastQueue()
        let toast = plain()

        XCTAssertTrue(queue.enqueue(toast))
        XCTAssertEqual(queue.current, toast)
    }

    func test_plainToast_isReplaced() {
        var queue = ToastQueue()
        queue.enqueue(plain("First"))
        let second = plain("Second")

        XCTAssertTrue(queue.enqueue(second))
        XCTAssertEqual(queue.current, second)
        XCTAssertTrue(queue.waiting.isEmpty, "A replaced plain toast is dropped, not queued")
    }

    func test_plainToast_isReplacedByAnError() {
        var queue = ToastQueue()
        queue.enqueue(plain())
        let failure = error()

        XCTAssertTrue(queue.enqueue(failure))
        XCTAssertEqual(queue.current, failure)
    }

    func test_errorWaitsBehindAnUndoToast() {
        var queue = ToastQueue()
        let undoToast = undo()
        queue.enqueue(undoToast)
        let failure = error()

        XCTAssertFalse(queue.enqueue(failure))
        XCTAssertEqual(queue.current, undoToast, "Undo stays reachable for its whole window (I17)")
        XCTAssertEqual(queue.waiting, [failure])
    }

    func test_waitingToast_showsAfterTheActionToastEnds() {
        var queue = ToastQueue()
        let undoToast = undo()
        queue.enqueue(undoToast)
        let failure = error()
        queue.enqueue(failure)

        let next = queue.finish(undoToast.id)

        XCTAssertEqual(next, failure)
        XCTAssertEqual(queue.current, failure)
        XCTAssertTrue(queue.waiting.isEmpty)
    }

    func test_finishingAStaleToast_changesNothing() {
        var queue = ToastQueue()
        let first = plain("First")
        queue.enqueue(first)
        let second = plain("Second")
        queue.enqueue(second)

        XCTAssertNil(queue.finish(first.id), "A replaced toast's timer must not close its successor")
        XCTAssertEqual(queue.current, second)
    }

    func test_actionToastsWaitInOrder_andANewerToastSupersedesAWaitingPlainOne() {
        var queue = ToastQueue()
        let firstUndo = undo("Logged text. Didn't connect?")
        queue.enqueue(firstUndo)
        queue.enqueue(plain("Waiting plain"))
        let secondUndo = undo("Logged call. Didn't connect?")
        queue.enqueue(secondUndo)
        let failure = error()
        queue.enqueue(failure)

        XCTAssertEqual(queue.waiting, [secondUndo, failure])
        XCTAssertEqual(queue.finish(firstUndo.id), secondUndo)
        XCTAssertEqual(queue.finish(secondUndo.id), failure)
        XCTAssertNil(queue.finish(failure.id))
        XCTAssertNil(queue.current)
    }

    func test_actionToast_replacesAPlainToast() {
        var queue = ToastQueue()
        queue.enqueue(plain())
        let undoToast = undo()

        XCTAssertTrue(queue.enqueue(undoToast))
        XCTAssertEqual(queue.current, undoToast)
    }

    func test_removeAll_clearsCurrentAndWaiting() {
        var queue = ToastQueue()
        queue.enqueue(undo())
        queue.enqueue(error())

        queue.removeAll()

        XCTAssertNil(queue.current)
        XCTAssertTrue(queue.waiting.isEmpty)
    }
}

@MainActor
final class ToastCenterQueueTests: XCTestCase {
    func test_errorWaitsBehindAnUndoToast_thenShowsWhenItIsDismissed() {
        let center = ToastCenter()
        var announced: [String] = []
        center.announce = { announced.append($0) }

        center.show("Removed Kate Bell", actionTitle: "Undo") {}
        center.showError(AppError(message: "Couldn't restore this contact."))

        XCTAssertEqual(center.current?.message, "Removed Kate Bell")
        XCTAssertEqual(announced, ["Removed Kate Bell. Undo"], "A waiting toast isn't announced until it shows")

        center.dismiss()

        XCTAssertEqual(center.current?.kind, .error)
        XCTAssertEqual(center.current?.message, "Couldn't restore this contact.")
        XCTAssertEqual(announced.last, "Couldn't restore this contact.")
    }

    func test_waitingToast_showsAfterTheActionFires() {
        let center = ToastCenter()
        center.announce = { _ in }
        var undone = false

        center.show("Logged 3 connections", actionTitle: "Forgot someone?") { undone = true }
        center.show("Logged a connection with Kate")
        center.fireAction()

        XCTAssertTrue(undone)
        XCTAssertEqual(center.current?.message, "Logged a connection with Kate")
    }

    func test_withdraw_removesTheToastOnScreen_andShowsTheNextOne() {
        let center = ToastCenter()
        center.announce = { _ in }

        let first = center.show("Logged text. Didn't connect?", actionTitle: "Undo") {}
        center.show("Logged a connection with Kate")
        center.withdraw(first)

        XCTAssertEqual(center.current?.message, "Logged a connection with Kate")
    }

    func test_withdraw_removesAWaitingToast() {
        let center = ToastCenter()
        center.announce = { _ in }

        center.show("Removed Kate Bell", actionTitle: "Undo") {}
        let waiting = center.show("Logged call. Didn't connect?", actionTitle: "Undo") {}
        center.withdraw(waiting)
        center.dismiss()

        XCTAssertNil(center.current)
    }

    func test_plainToast_isReplaced() {
        let center = ToastCenter()
        center.announce = { _ in }

        center.show("Logged a connection with Kate")
        center.showError(.saveFailed("test"))

        XCTAssertEqual(center.current?.kind, .error)
    }

    func test_onlyTheTopmostHostDraws() {
        let center = ToastCenter()
        let home = UUID()
        let detail = UUID()

        center.registerHost(home)
        center.registerHost(detail)
        XCTAssertTrue(center.isActiveHost(detail))
        XCTAssertFalse(center.isActiveHost(home))

        center.unregisterHost(detail)
        XCTAssertTrue(center.isActiveHost(home), "Closing the sheet hands the toast back to Home")
    }
}
