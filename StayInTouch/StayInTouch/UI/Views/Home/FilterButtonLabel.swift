//
//  FilterButtonLabel.swift
//  KeepInTouch
//
//  The Home filter button's glyph (P34): the outline filter glyph always,
//  with an ink count badge at its top-trailing corner when filters are on.
//  No filled circle. The count is also the button's accessibility value, so
//  the state never rests on the glyph alone (I57).
//

import SwiftUI

struct FilterButtonLabel: View {
    let count: Int

    var body: some View {
        Image(systemName: Symbols.filter)
            .overlay(alignment: .topTrailing) {
                if count > 0 {
                    Text("\(count)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.onInk)
                        .padding(.horizontal, 4)
                        .frame(minWidth: 15, minHeight: 15)
                        .background(Capsule().fill(DS.Colors.ink))
                        .offset(x: 9, y: -8)
                        .accessibilityHidden(true)
                }
            }
    }

    /// "Off", "1 filter on", "2 filters on".
    nonisolated static func accessibilityValue(count: Int) -> String {
        switch count {
        case ..<1: return "Off"
        case 1: return "1 filter on"
        default: return "\(count) filters on"
        }
    }
}
