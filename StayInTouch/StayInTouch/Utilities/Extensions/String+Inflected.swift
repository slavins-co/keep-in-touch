//
//  String+Inflected.swift
//  KeepInTouch
//

import Foundation

extension String {
    /// Plain text from a localized string whose `^[...](inflect: true)` spans
    /// Foundation inflects, so "^[1 contact](inflect: true)" reads "1 contact"
    /// and "^[2 contact](inflect: true)" reads "2 contacts".
    static func inflected(_ resource: LocalizedStringResource) -> String {
        String(AttributedString(localized: resource).characters)
    }
}
