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
    func testShorteningAFrequency_lowersItsWarning_andSaveStaysOn() async throws {
        let sheet = CadenceEditorSheet(
            cadence: TestFactory.makeCadence(name: "Weekly", frequencyDays: 7),
            existingNames: [], defaultSortOrder: 0, onSave: { _, _ in }, onCancel: {}
        )
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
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

        let elements = elements(under: window)
        let shown = elements.compactMap(\.accessibilityLabel).filter { $0.hasSuffix(", Increment") }
        XCTAssertEqual(shown, ["2 days, Increment", "1 day, Increment"], "days, then warning")
        let save = try XCTUnwrap(elements.first { $0.accessibilityLabel == "Save" })
        XCTAssertFalse(save.accessibilityTraits.contains(.notEnabled), "Save is off")
    }

    private func steppers(in view: UIView) -> [UIStepper] {
        (view as? UIStepper).map { [$0] } ?? view.subviews.flatMap(steppers)
    }

    private func elements(under object: NSObject) -> [NSObject] {
        if object.isAccessibilityElement { return [object] }
        let children = (object.accessibilityElements as? [NSObject]) ?? (object as? UIView)?.subviews ?? []
        return children.flatMap { elements(under: $0) }
    }
}
