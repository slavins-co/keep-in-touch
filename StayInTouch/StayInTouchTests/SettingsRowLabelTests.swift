//
//  SettingsRowLabelTests.swift
//  KeepInTouchTests
//
//  #513: at accessibility sizes a Settings row title wider than the row
//  shrinks to fit on one line instead of hyphenating ("Notifica-tions").
//

import XCTest
import SwiftUI
@testable import StayInTouch

@MainActor
final class SettingsRowLabelTests: XCTestCase {

    private func renderedHeight(width: CGFloat?, title: String = "Notifications") -> CGFloat {
        let label = SettingsRowLabel(title: title, systemImage: "bell")
            .environment(\.dynamicTypeSize, .accessibility5)
        let renderer = ImageRenderer(content: label.frame(width: width))
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        return renderer.uiImage?.size.height ?? 0
    }

    func test_longTitle_atAX5_staysOnOneLineInANarrowRow() {
        // "Notifications" is about 284 pt wide at AX 5; 240 pt is narrower
        // than any phone's row leaves it.
        let oneLine = renderedHeight(width: nil)
        let narrow = renderedHeight(width: 240)
        XCTAssertGreaterThan(oneLine, 0)
        XCTAssertLessThanOrEqual(narrow, oneLine + 1, "The title wrapped instead of shrinking")
    }

    func test_multiWordTitle_atAX5_stillWrapsBetweenWords() {
        // Shrinking a long multi-word title would truncate it; it wraps.
        let title = "Reset last contact dates…"
        let oneLine = renderedHeight(width: nil, title: title)
        let narrow = renderedHeight(width: 240, title: title)
        XCTAssertGreaterThan(narrow, oneLine * 1.5)
    }

    func test_onlyOneWordTitlesShrink() {
        XCTAssertTrue(SettingsRowLabel.shrinksToOneLine("Notifications"))
        XCTAssertFalse(SettingsRowLabel.shrinksToOneLine("Stats & insights"))
    }
}
