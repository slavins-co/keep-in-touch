//
//  FrequencyWarningTests.swift
//  KeepInTouchTests
//
//  #594: shortening a frequency to its warning or less grayed out Save
//  without saying why. The warning now follows the days down.
//

import SwiftUI
import UIKit
import XCTest
@testable import StayInTouch

@MainActor
final class FrequencyWarningTests: XCTestCase {
    /// Weekly: 7 days with 2 of warning, stepped down to 2 days.
    func testShorteningAFrequency_lowersItsWarning() async throws {
        let sheet = CadenceEditorSheet(
            cadence: TestFactory.makeCadence(name: "Weekly", frequencyDays: 7),
            existingNames: [], defaultSortOrder: 0, onSave: { _, _ in }, onCancel: {}
        )
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        window.rootViewController = UIHostingController(rootView: sheet)
        window.isHidden = false
        window.layoutIfNeeded()
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(300))

        // SwiftUI reads each press as a step from zero.
        let days = try XCTUnwrap(steppers(in: window).first)
        for _ in 0..<5 {
            days.value = -1
            days.sendActions(for: .valueChanged)
            try await Task.sleep(for: .milliseconds(80))
        }

        // 2 days allow 1 of warning at most, so the warning can't go up any
        // further. Left at 2, over that limit, it could, and Save was off. Not
        // read through the accessibility tree: that is empty on a fresh
        // simulator, such as CI's.
        XCTAssertEqual(steppers(in: window).last?.maximumValue, 0, "the warning is not at its limit")
    }

    private func steppers(in view: UIView) -> [UIStepper] {
        (view as? UIStepper).map { [$0] } ?? view.subviews.flatMap(steppers)
    }
}
