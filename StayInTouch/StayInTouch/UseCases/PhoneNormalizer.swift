//
//  PhoneNormalizer.swift
//  KeepInTouch
//

import Foundation

/// Normalizes phone-number strings to digits-only with a country code, suitable
/// for messenger universal links (e.g. https://wa.me/14155551212).
///
/// This is deliberately lightweight - no libphonenumber. If the input starts
/// with `+`, or with the `00` (`011` in the US and Canada, `0011` in Australia,
/// `010` in Japan) dialed in its place, we trust the digits that follow. If it
/// doesn't, we prepend the dialing code derived from `defaultRegion` (typically
/// `Locale.current.region`), without the leading 0 that many regions dial only
/// at home (#585). A written "(0)" is that same 0 and is dropped, except in
/// Italy, where the 0 is part of the number.
///
/// Edge case: a US user messaging a UK contact whose stored number lacks
/// `+44` will get a `+1`-prefixed number — wrong, but a documented limitation.
/// Mitigation is contact-side: store numbers with explicit country code.
enum PhoneNormalizer {
    /// Returns E.164-style digits (no `+`) or `nil` if input has no extractable digits.
    /// - Parameters:
    ///   - raw: phone number as stored (any format).
    ///   - defaultRegion: ISO 3166-1 alpha-2 region code used to derive country
    ///     code when `raw` lacks an explicit `+` prefix. Defaults to the user's
    ///     current locale region.
    static func normalize(_ raw: String, defaultRegion: String? = Locale.current.region?.identifier) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let region = defaultRegion?.uppercased()
        let isNorthAmerica = region == "US" || region == "CA"

        var (digits, hasExplicitCountryCode) = splitExitCode(trimmed, region: region)
        let isItalian = hasExplicitCountryCode ? digits.hasPrefix("39") : region == "IT"
        if !isItalian {
            let withoutWrittenZero = trimmed.replacingOccurrences(of: "(0)", with: "")
            digits = splitExitCode(withoutWrittenZero, region: region).digits
        }
        guard !digits.isEmpty else { return nil }

        if hasExplicitCountryCode {
            return digits
        }
        guard let region, let dialingCode = dialingCode(forRegion: region) else {
            // Couldn't determine country code; return digits as-is.
            // The messenger link may still resolve for the user's own region.
            return digits
        }
        // "1 415 555 1212" already has its country code.
        if isNorthAmerica, digits.count == 11, digits.hasPrefix("1") {
            return digits
        }
        if usesTrunkZero(region: region), digits.hasPrefix("0") {
            digits.removeFirst()
        }
        return dialingCode + digits
    }

    /// The digits of `text` without a leading "00" (or the region's own exit
    /// code), and whether it starts with a country code: after one of those,
    /// or after "+".
    private static func splitExitCode(_ text: String, region: String?) -> (digits: String, hasCountryCode: Bool) {
        let digits = text.filter { $0.isNumber }
        if text.hasPrefix("+") { return (digits, true) }
        // The region's own code first: Australia's "0011" also starts with "00".
        for code in [regionalExitCode(region: region), "00"].compactMap({ $0 }) where digits.hasPrefix(code) {
            return (String(digits.dropFirst(code.count)), true)
        }
        return (digits, false)
    }

    /// What a region dials before a country code, where it isn't "00".
    private static func regionalExitCode(region: String?) -> String? {
        switch region {
        case "US", "CA": return "011"
        case "AU": return "0011"
        case "JP": return "010"
        default: return nil
        }
    }

    /// Regions that dial a 0 in front of a number only at home. Italy keeps
    /// its 0 abroad; ES, PT, NO, DK, SG, HK and MX have none.
    private static func usesTrunkZero(region: String) -> Bool {
        switch region {
        case "GB", "AU", "DE", "FR", "NL", "BE", "CH", "AT", "SE", "FI", "IE",
             "BR", "AR", "JP", "KR", "CN", "IN", "NZ", "ZA":
            return true
        default:
            return false
        }
    }

    /// Permissive phone filter that keeps digits and the leading `+`. Used by
    /// `tel:` and `sms:` URL builders — the native dialer/Messages tolerate
    /// loose formatting and don't require full E.164 normalization. Returns
    /// `nil` for inputs that contain no dialable characters at all (so the
    /// caller can short-circuit URL construction).
    ///
    /// **Byte-identical** to the prior inline `phone.filter { $0.isNumber
    /// || $0 == "+" }` at CallerRouter.telURL and MessengerRouter.url(.iMessage).
    static func dialableDigits(_ phone: String) -> String? {
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        return digits.isEmpty ? nil : digits
    }

    /// Minimal map of common region codes to dialing codes. Add entries as needed.
    private static func dialingCode(forRegion region: String) -> String? {
        switch region {
        case "US", "CA": return "1"
        case "GB": return "44"
        case "AU": return "61"
        case "DE": return "49"
        case "FR": return "33"
        case "ES": return "34"
        case "IT": return "39"
        case "NL": return "31"
        case "BE": return "32"
        case "CH": return "41"
        case "AT": return "43"
        case "SE": return "46"
        case "NO": return "47"
        case "DK": return "45"
        case "FI": return "358"
        case "IE": return "353"
        case "PT": return "351"
        case "MX": return "52"
        case "BR": return "55"
        case "AR": return "54"
        case "JP": return "81"
        case "KR": return "82"
        case "CN": return "86"
        case "IN": return "91"
        case "SG": return "65"
        case "HK": return "852"
        case "NZ": return "64"
        case "ZA": return "27"
        default: return nil
        }
    }
}
