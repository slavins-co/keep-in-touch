//
//  AllCaughtUpView.swift
//  KeepInTouch
//
//  Quiet line shown on Home when the user is tracking people but no one
//  is overdue or due soon (#283, restyled in #405: plain text, no glyph).
//

import SwiftUI

struct AllCaughtUpView: View {
    var body: some View {
        Text("\(WidgetDataProvider.caughtUpTitle) \(WidgetDataProvider.caughtUpDetail)")
            .font(DS.Typography.meta)
            .foregroundStyle(DS.Colors.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    List {
        AllCaughtUpView()
    }
}
