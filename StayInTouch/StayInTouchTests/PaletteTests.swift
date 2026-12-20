//
//  PaletteTests.swift
//  StayInTouchTests
//
//  Locks DESIGN.md's color table (#446): the hex pairs the app and the widget
//  share, the Increased Contrast step for `secondaryText`, and that the asset
//  catalog colors (AccentColor, Paper) match the tokens they mirror.
//

import XCTest
import SwiftUI
import UIKit
@testable import StayInTouch

@MainActor
final class PaletteTests: XCTestCase {

    private func traits(_ style: UIUserInterfaceStyle, contrast: UIAccessibilityContrast = .normal) -> UITraitCollection {
        UITraitCollection { traits in
            traits.userInterfaceStyle = style
            traits.accessibilityContrast = contrast
        }
    }

    private func rgb(_ color: UIColor, _ traits: UITraitCollection) -> [Int] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b].map { Int(($0 * 255).rounded()) }
    }

    private func rgb(hex: String) -> [Int] {
        let value = Int(hex, radix: 16) ?? 0
        return [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF]
    }

    // MARK: - Hex values (DESIGN.md Color)

    func test_tokens_matchDesignTable() {
        XCTAssertEqual(Palette.inkHex, .init(light: "1F3B63", dark: "93B4E3"))
        XCTAssertEqual(Palette.pastDueHex, .init(light: "A8321F", dark: "FF8C73"))
        XCTAssertEqual(Palette.paperHex, .init(light: "FAFAFB", dark: "0E1014"))
        XCTAssertEqual(Palette.onInkHex, .init(light: "FFFFFF", dark: "0E1014"))
        XCTAssertEqual(Palette.stampPaperHex, .init(light: "FBFAF7", dark: "2A303B"))
        XCTAssertEqual(Palette.stampEdgeHex, .init(light: "A9AFBB", dark: "566072"))
        XCTAssertEqual(
            Palette.secondaryTextHex,
            .init(light: "5C6170", dark: "A0A7B4", increasedContrastLight: "414957", increasedContrastDark: "C3CAD5")
        )
    }

    // MARK: - The adaptive helper's contrast branch

    func test_secondaryText_stepsUpUnderIncreasedContrast() {
        let pair = Palette.secondaryTextHex
        XCTAssertEqual(pair.hex(for: traits(.light)), "5C6170")
        XCTAssertEqual(pair.hex(for: traits(.dark)), "A0A7B4")
        XCTAssertEqual(pair.hex(for: traits(.light, contrast: .high)), "414957")
        XCTAssertEqual(pair.hex(for: traits(.dark, contrast: .high)), "C3CAD5")
    }

    func test_pairWithoutContrastStep_keepsItsValueUnderIncreasedContrast() {
        let pair = Palette.inkHex
        XCTAssertEqual(pair.hex(for: traits(.light, contrast: .high)), "1F3B63")
        XCTAssertEqual(pair.hex(for: traits(.dark, contrast: .high)), "93B4E3")
    }

    func test_unspecifiedStyle_resolvesLight() {
        XCTAssertEqual(Palette.pastDueHex.hex(for: UITraitCollection()), "A8321F")
    }

    func test_color_resolvesEachTrait() {
        let ui = UIColor(Palette.secondaryText)
        XCTAssertEqual(rgb(ui, traits(.light)), rgb(hex: "5C6170"))
        XCTAssertEqual(rgb(ui, traits(.dark)), rgb(hex: "A0A7B4"))
        XCTAssertEqual(rgb(ui, traits(.light, contrast: .high)), rgb(hex: "414957"))
        XCTAssertEqual(rgb(ui, traits(.dark, contrast: .high)), rgb(hex: "C3CAD5"))
    }

    func test_designSystem_readsThePalette() {
        let ui = UIColor(DS.Colors.secondaryText)
        XCTAssertEqual(rgb(ui, traits(.light, contrast: .high)), rgb(hex: "414957"))
        XCTAssertEqual(rgb(UIColor(DS.Colors.pastDue), traits(.dark)), rgb(hex: "FF8C73"))
        XCTAssertEqual(rgb(UIColor(DS.Colors.ink), traits(.light)), rgb(hex: "1F3B63"))
    }

    // MARK: - Asset catalog mirrors

    func test_accentColorAsset_isInk() throws {
        let accent = try XCTUnwrap(UIColor(named: "AccentColor"))
        XCTAssertEqual(rgb(accent, traits(.light)), rgb(hex: Palette.inkHex.light))
        XCTAssertEqual(rgb(accent, traits(.dark)), rgb(hex: Palette.inkHex.dark))
    }

    func test_paperAsset_matchesPaperToken() throws {
        let paper = try XCTUnwrap(UIColor(named: "Paper"))
        XCTAssertEqual(rgb(paper, traits(.light)), rgb(hex: Palette.paperHex.light))
        XCTAssertEqual(rgb(paper, traits(.dark)), rgb(hex: Palette.paperHex.dark))
    }

    // MARK: - Filled buttons (#434)

    /// Every filled button (Log a connection, onboarding, paywall, the
    /// selection bar) labels its ink fill in `onInk`. White on the light
    /// dark-mode ink fails AA, so the pair must clear 4.5:1 in every
    /// appearance, Increased Contrast included.
    func test_onInkLabel_onInkFill_meetsAAInEveryAppearance() {
        let appearances: [(String, UITraitCollection)] = [
            ("light", traits(.light)),
            ("dark", traits(.dark)),
            ("light, increased contrast", traits(.light, contrast: .high)),
            ("dark, increased contrast", traits(.dark, contrast: .high))
        ]
        for (name, appearance) in appearances {
            let ratio = AvatarColors.contrastRatio(
                Palette.inkHex.hex(for: appearance),
                Palette.onInkHex.hex(for: appearance)
            )
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "onInk on ink in \(name): \(ratio)")
        }
    }

    func test_whiteLabel_onDarkModeInk_failsAA() {
        // Why `onInk` is near-black in dark mode, not white.
        let ratio = AvatarColors.contrastRatio(Palette.inkHex.dark, "FFFFFF")
        XCTAssertLessThan(ratio, 4.5)
    }
}
