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

    private func renderedHeight(width: CGFloat?) -> CGFloat {
        let label = SettingsRowLabel(title: "Notifications", systemImage: "bell")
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
}
