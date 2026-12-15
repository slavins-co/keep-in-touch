//
//  BrandColors.swift
//  KeepInTouch
//
//  Single source of truth for brand color hex values shared across the
//  main app's DesignSystem and the widget extension. Widgets run in a
//  separate process and can't import DesignSystem.swift, so brand hex
//  values lived in two places before — see issue #285.
//
//  Pattern: expose both the raw hex string (for places that build
//  adaptive light/dark variants from strings) and the resolved SwiftUI
//  Color (for direct use). Semantic / adaptive wrapping still belongs
//  in DesignSystem.swift.
//

import SwiftUI

enum BrandColors {
    /// Hero accent green, light appearance. Matches the light entry of
    /// `AccentColor.colorset`. Brand identity color used for the detail-view
    /// CTA container, the search focus ring (light), the filter accent
    /// (light), and the widget's "all caught up" glyph.
    static let heroAccentGreenHex = "3D6B4F"

    /// Hero accent green, dark appearance (#404). Matches the dark entry of
    /// `AccentColor.colorset`: about 6.1:1 on black, 4.9:1 on #1C1C1E, where
    /// the light value is only about 3.4:1 on black.
    static let heroAccentGreenDarkHex = "4E9A66"

    /// Adaptive accent: `heroAccentGreenHex` in light, `heroAccentGreenDarkHex`
    /// in dark. Widgets cannot read the app's asset catalog, so this mirrors it.
    static let heroAccentGreen = Color(UIColor { trait in
        UIColor(Color(hex: trait.userInterfaceStyle == .dark ? heroAccentGreenDarkHex : heroAccentGreenHex))
    })
}
