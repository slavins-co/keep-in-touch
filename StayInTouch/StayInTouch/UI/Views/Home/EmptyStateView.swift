//
//  EmptyStateView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//
//  Thin wrapper over `ContentUnavailableView` (#405) so empty states read
//  like the system's: symbol, title, one plain sentence, optional action.
//

import SwiftUI

struct EmptyStateView: View {
    let title: String
    let message: String
    let systemImage: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            if !message.isEmpty {
                Text(message)
            }
        } actions: {
            if let actionTitle, let action {
                Button(actionTitle, action: action)
            }
        }
    }
}
