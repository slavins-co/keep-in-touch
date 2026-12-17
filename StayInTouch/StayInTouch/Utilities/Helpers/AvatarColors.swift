//
//  AvatarColors.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import SwiftUI

/// Avatar color palette. Single source of truth for both:
///   1. Random hex assignment (`AvatarColors.randomHex()`)
///   2. The stored key the stamp's muted fields are looked up by
///      (`StampFields`, #450). The stamp draws `StampFields`' colors, not
///      this file's light/dark pairs.
///
/// Adding a 9th color takes an entry here and a field in `StampFields`
/// (`StampViewTests` fails until both exist); a missing field draws lilac.
enum AvatarColors {
    /// One palette entry. `lightHex` is the stored avatar color (still
    /// written to `Person.avatarColor` and used as the light-mode
    /// background, white text on top). `darkBackgroundHex` and
    /// `darkTextHex` are the muted variants the dark mode addendum spec
    /// prescribes.
    struct PaletteEntry {
        /// Hex stored on `Person.avatarColor`. Light-mode background.
        /// Includes `#` prefix to match the prior `palette: [String]` format
        /// that callers serialized verbatim.
        let lightHex: String
        /// Dark-mode background (no `#` — passed directly to `Color(hex:)`).
        let darkBackgroundHex: String
        /// Dark-mode text color on the dark background.
        let darkTextHex: String
        /// Light-mode initials color on `lightHex`. A dark ink of the same
        /// hue: white failed WCAG AA on every pastel here (1.4-2.8:1, #405).
        let lightTextHex: String
    }

    /// Palette entries. `lightHex` and the dark values are unchanged from
    /// the prior `palette: [String]` and `DS.Colors.avatarColors` switch;
    /// `lightTextHex` reuses each dark background as ink (green needs a
    /// deeper one to clear 4.5:1). See `Color.normalize(hex:)` for the normalization used to
    /// match a stored hex against an entry.
    static let entries: [PaletteEntry] = [
        PaletteEntry(lightHex: "#FF6B6B", darkBackgroundHex: "3D2010", darkTextHex: "FDBA74", lightTextHex: "3D2010"),  // Red / Orange-ish
        PaletteEntry(lightHex: "#4ECDC4", darkBackgroundHex: "0D3D3D", darkTextHex: "5EEAD4", lightTextHex: "0D3D3D"),  // Teal
        PaletteEntry(lightHex: "#95E1D3", darkBackgroundHex: "0D3D3D", darkTextHex: "5EEAD4", lightTextHex: "0D3D3D"),  // Mint
        PaletteEntry(lightHex: "#F38181", darkBackgroundHex: "3D2010", darkTextHex: "FDBA74", lightTextHex: "3D2010"),  // Pink-Red
        PaletteEntry(lightHex: "#AA96DA", darkBackgroundHex: "2D1B4E", darkTextHex: "D8B4FE", lightTextHex: "2D1B4E"),  // Purple
        PaletteEntry(lightHex: "#FCBAD3", darkBackgroundHex: "2D1B4E", darkTextHex: "D8B4FE", lightTextHex: "2D1B4E"),  // Light Pink
        PaletteEntry(lightHex: "#FFD93D", darkBackgroundHex: "3D2E10", darkTextHex: "FCD34D", lightTextHex: "3D2E10"),  // Yellow / Amber
        PaletteEntry(lightHex: "#6BCB77", darkBackgroundHex: "2D5040", darkTextHex: "4ADE80", lightTextHex: "1F3D30")   // Green
    ]

    /// Hexes the legacy `palette: [String]` exposed — retained for
    /// callers that just want a random light-mode hex.
    static var palette: [String] {
        entries.map(\.lightHex)
    }

    static func randomHex() -> String {
        palette.randomElement() ?? "#FF6B6B"
    }

    /// One palette color per contact identifier, the same on every launch
    /// (FNV-1a over the UTF-8 bytes; `hashValue` is seeded per process). The
    /// onboarding picker draws a contact's stamp in it and the import stores
    /// it, so the stamp keeps its color from the picker to Home (P23, #465).
    static func stableHex(for identifier: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in identifier.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return palette[Int(hash % UInt64(palette.count))]
    }

    /// Near-black ink for unknown light backgrounds (system label black).
    static let darkInkHex = "1C1C1E"

    /// Palette color used when a person has no stored avatar color or a
    /// malformed one, so initials always sit on a tested background/ink pair.
    static var fallbackEntry: PaletteEntry { entries[entries.count - 1] }

    /// `hex` when it parses as a color, otherwise the fallback entry's hex.
    static func resolvedHex(_ hex: String) -> String {
        rgbHex(hex) == nil ? fallbackEntry.lightHex : hex
    }

    /// Six-digit `RRGGBB` for a 3-, 6- or 8-digit (ARGB) hex, matching how
    /// `Color(hex:)` reads it; nil for anything else.
    static func rgbHex(_ hex: String) -> String? {
        let cleaned = Color.normalize(hex: hex)
        guard cleaned.allSatisfy(\.isHexDigit) else { return nil }
        switch cleaned.count {
        case 3: return cleaned.map { "\($0)\($0)" }.joined()
        case 6: return cleaned
        case 8: return String(cleaned.suffix(6))
        default: return nil
        }
    }

    /// Initials color for a light-mode avatar background: the entry's own
    /// ink, or for a hex outside the palette, whichever of white and
    /// `darkInkHex` has the higher contrast.
    static func lightModeTextHex(forBackground hex: String) -> String {
        if let entry = entry(forLightHex: hex) { return entry.lightTextHex }
        guard rgbHex(hex) != nil else { return fallbackEntry.lightTextHex }
        let white = "FFFFFF"
        return contrastRatio(hex, white) >= contrastRatio(hex, darkInkHex) ? white : darkInkHex
    }

    /// WCAG 2 contrast ratio between two `RRGGBB` hexes (1...21).
    static func contrastRatio(_ a: String, _ b: String) -> Double {
        let la = relativeLuminance(a)
        let lb = relativeLuminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private static func relativeLuminance(_ hex: String) -> Double {
        var value: UInt64 = 0
        Scanner(string: rgbHex(hex) ?? "000000").scanHexInt64(&value)
        let channels = [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF].map { raw -> Double in
            let c = Double(raw) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
    }

    /// Looks up a palette entry whose `lightHex` matches the supplied
    /// hex (after normalization). Returns `nil` when no entry matches —
    /// callers should fall back to the accent-green default.
    static func entry(forLightHex hex: String) -> PaletteEntry? {
        let target = Color.normalize(hex: hex).uppercased()
        return entries.first { entry in
            Color.normalize(hex: entry.lightHex).uppercased() == target
        }
    }
}
