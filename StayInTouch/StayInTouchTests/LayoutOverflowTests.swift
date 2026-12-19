//
//  LayoutOverflowTests.swift
//  KeepInTouchTests
//
//  Automated layout check at the Duo and iPad widths (#373): hosts a view at a
//  proposed width and asserts it neither overflows that width nor stays at a
//  fixed height when text grows. Reintroducing a fixed 50pt height on
//  SelectionActionBar's empty prompt makes `testSelectionBar_growsWithText...`
//  fail. The widths come from LayoutSize, the same list the previews use.
//

import SwiftUI
import UIKit
import XCTest
@testable import StayInTouch

@MainActor
final class LayoutOverflowTests: XCTestCase {
    private let widths: [CGFloat] = LayoutSize.allCases.map(\.width)

    /// The size the view wants when offered `width` and unlimited height.
    private func fittedSize<V: View>(_ view: V, width: CGFloat, dynamicType: DynamicTypeSize) -> CGSize {
        let host = UIHostingController(rootView: view.environment(\.dynamicTypeSize, dynamicType))
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }

    func testSelectionBar_fitsEveryWidth() {
        for width in widths {
            for size in [DynamicTypeSize.large, .accessibility5] {
                for bar in [
                    SelectionActionBar(count: 0, onCommit: {}),
                    SelectionActionBar(count: 12, onCommit: {}),
                    SelectionActionBar(count: 12, isEditingBatch: true, onCommit: {}),
                ] {
                    let fitted = fittedSize(bar, width: width, dynamicType: size)
                    XCTAssertLessThanOrEqual(fitted.width, width + 0.5, "Selection bar overflows \(width)pt at \(size)")
                }
            }
        }
    }

    func testSelectionBar_growsWithTextAtNarrowWidth() {
        let width = LayoutSize.duoSplitNarrow.width
        let normal = fittedSize(SelectionActionBar(count: 0, onCommit: {}), width: width, dynamicType: .large)
        let huge = fittedSize(SelectionActionBar(count: 0, onCommit: {}), width: width, dynamicType: .accessibility5)
        XCTAssertGreaterThan(huge.height, normal.height, "Empty prompt must grow with Dynamic Type, not clip at a fixed height")
    }

    func testHeadline_fitsEveryWidth() {
        for width in widths {
            let view = HomeHeadlineBlock(headline: "3 people are past due", subline: "\(PreviewFixtures.longName) is next")
            let fitted = fittedSize(view, width: width, dynamicType: .accessibility3)
            XCTAssertLessThanOrEqual(fitted.width, width + 0.5, "Headline overflows \(width)pt")
        }
    }
}
