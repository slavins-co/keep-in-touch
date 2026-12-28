//
//  SiriPeopleObserverTests.swift
//  KeepInTouchTests
//

import XCTest
@testable import StayInTouch

@MainActor
final class SiriPeopleObserverTests: XCTestCase {
    private var updates = 0

    private func makeObserver(_ center: NotificationCenter) -> SiriPeopleObserver {
        SiriPeopleObserver(center: center, delay: .milliseconds(50)) { [weak self] in self?.updates += 1 }
    }

    func testStart_tellsSiriAtLaunch_once() {
        let observer = makeObserver(NotificationCenter())
        observer.start()
        observer.start()
        XCTAssertEqual(updates, 1)
    }

    func testEveryKindOfChange_tellsSiriAgain() async throws {
        let center = NotificationCenter()
        let observer = makeObserver(center)
        observer.start()
        for (index, name) in [Notification.Name.personDidChange, .contactsDidSync, .settingsDidChange, .dataDidErase].enumerated() {
            center.post(name: name, object: nil)
            try await Task.sleep(for: .milliseconds(300))
            XCTAssertEqual(updates, index + 2, name.rawValue)
        }
    }

    func testABurstOfChanges_tellsSiriOnce() async throws {
        let center = NotificationCenter()
        let observer = makeObserver(center)
        observer.start()
        for _ in 1...20 { center.post(name: .personDidChange, object: nil) }
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(updates, 2)
    }
}
