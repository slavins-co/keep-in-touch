//
//  Palette.swift
//  KeepInTouch
//
//  DESIGN.md's color tokens (#446), defined once for both targets. The widget
//  can't see `UI/DesignSystem.swift`, so the values live here and
//  `DS.Colors` reads them. Neutrals carry the page, ink is the one accent,
//  brick (`pastDue`) is the only status color. `AccentColor` in both asset
//  catalogs mirrors `ink`, and the app's `Paper` asset mirrors `paper`
//  (`PaletteTests` pins both).
//

import SwiftUI
import UIKit

enum Palette {

    /// A light and dark hex value, with an optional step for Increased
    /// Contrast (Settings > Accessibility > Display & Text Size).
    struct HexPair: Equatable, Sendable {
        let light: String
        let dark: String
        var increasedContrastLight: String?
        var increasedContrastDark: String?

        /// The hex this pair resolves to for a trait collection. An
        /// unspecified style reads as light; a pair with no contrast step
        /// keeps its value under Increased Contrast.
        func hex(for traits: UITraitCollection) -> String {
            let high = traits.accessibilityContrast == .high
            if traits.userInterfaceStyle == .dark {
                return high ? (increasedContrastDark ?? dark) : dark
            }
            return high ? (increasedContrastLight ?? light) : light
        }

        var color: Color {
            let pair = self
            return Color(UIColor { traits in UIColor(Color(hex: pair.hex(for: traits))) })
        }
    }

    // MARK: - Values (DESIGN.md Color)

    /// Everything tappable, the postmark, the app name on onboarding.
    static let inkHex = HexPair(light: "1F3B63", dark: "93B4E3")
    /// Past-due lines only, due today included. Never on a count, a section
    /// label or a symbol on its own.
    static let pastDueHex = HexPair(light: "A8321F", dark: "FF8C73")
    /// The page on Home, Contacts, person detail and onboarding; the widget
    /// background.
    static let paperHex = HexPair(light: "FAFAFB", dark: "0E1014")
    /// Supporting text on paper and on sheets. Replaces system `.secondary`,
    /// which is 3.4:1 on paper in light mode.
    static let secondaryTextHex = HexPair(
        light: "5C6170", dark: "A0A7B4",
        increasedContrastLight: "414957", increasedContrastDark: "C3CAD5"
    )
    /// Labels on an ink fill.
    static let onInkHex = HexPair(light: "FFFFFF", dark: "0E1014")
    /// The stamp's body.
    static let stampPaperHex = HexPair(light: "FBFAF7", dark: "2A303B")
    /// The stamp's perforated edge.
    static let stampEdgeHex = HexPair(light: "A9AFBB", dark: "566072")

    // MARK: - Colors

    static let ink = inkHex.color
    static let pastDue = pastDueHex.color
    static let paper = paperHex.color
    static let secondaryText = secondaryTextHex.color
    static let onInk = onInkHex.color
    static let stampPaper = stampPaperHex.color
    static let stampEdge = stampEdgeHex.color
}
