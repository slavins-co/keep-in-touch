//
//  BrandColorsTests.swift
//  StayInTouchTests
//
//  Locks in the brand hex string shared between the app's DesignSystem
//  and the widget. Accidental edits to the hex constant should surface
//  as a test failure rather than a silent visual drift.
//

import XCTest
import SwiftUI
@testable import StayInTouch

@MainActor
final class BrandColorsTests: XCTestCase {

    func test_heroAccentGreenHex_isBrandValue() {
        XCTAssertEqual(BrandColors.heroAccentGreenHex, "3D6B4F")
    }

    func test_heroAccentGreenDarkHex_isBrandValue() {
        XCTAssertEqual(BrandColors.heroAccentGreenDarkHex, "4E9A66")
    }

    func test_heroAccentGreen_resolvesFromSharedHexPerAppearance() {
        let light = UITraitCollection(userInterfaceStyle: .light)
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        let ui = UIColor(BrandColors.heroAccentGreen)
        XCTAssertEqual(ui.resolvedColor(with: light), UIColor(Color(hex: BrandColors.heroAccentGreenHex)).resolvedColor(with: light))
        XCTAssertEqual(ui.resolvedColor(with: dark), UIColor(Color(hex: BrandColors.heroAccentGreenDarkHex)).resolvedColor(with: dark))
    }

    func test_accentAsset_matchesBrandHexInBothAppearances() throws {
        // AccentColor lives in the host app's catalog (Bundle.main); the test bundle has none.
        let asset = try XCTUnwrap(UIColor(named: "AccentColor"))
        for (style, hex) in [(UIUserInterfaceStyle.light, BrandColors.heroAccentGreenHex),
                             (.dark, BrandColors.heroAccentGreenDarkHex)] {
            let trait = UITraitCollection(userInterfaceStyle: style)
            let expected = UIColor(Color(hex: hex)).resolvedColor(with: trait)
            var a: (CGFloat, CGFloat, CGFloat) = (0, 0, 0), b: (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
            var alpha: CGFloat = 0
            asset.resolvedColor(with: trait).getRed(&a.0, green: &a.1, blue: &a.2, alpha: &alpha)
            expected.getRed(&b.0, green: &b.1, blue: &b.2, alpha: &alpha)
            XCTAssertEqual(a.0, b.0, accuracy: 0.01)
            XCTAssertEqual(a.1, b.1, accuracy: 0.01)
            XCTAssertEqual(a.2, b.2, accuracy: 0.01)
        }
    }
}
