//
//  TouchMethodPicker.swift
//  KeepInTouch
//
//  Created by Codex on 5/17/26.
//

import SwiftUI

/// Picker for the touch method. Used by both `LogTouchModal` (new touches)
/// and `EditTouchModal` (existing touches).
///
/// Layout: 4-tile primary row (Text / Call / In person / More…). The 4th tile
/// opens a sheet with secondary methods (FaceTime / Email / Other). When a
/// secondary method is currently selected, the 4th tile renders as that
/// method with a checkmark so the current selection stays visible without
/// reopening the sheet.
///
/// Replaces the pre-#299 `ForEach(TouchMethod.allCases)` layout which
/// became cramped after PR #296 added routing-only cases to the enum.
struct TouchMethodPicker: View {
    @Binding var selection: TouchMethod

    @State private var showingMoreSheet = false

    private static let primary: [TouchMethod] = [.text, .call, .irl]
    private static let secondary: [TouchMethod] = [.facetime, .email, .other]

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            ForEach(Self.primary, id: \.self) { method in
                tile(for: method)
            }
            moreTile
        }
        .sheet(isPresented: $showingMoreSheet) {
            moreSheetContent
        }
    }

    @ViewBuilder
    private func tile(for method: TouchMethod) -> some View {
        Button {
            selection = method
        } label: {
            tileLabel(
                icon: DS.touchMethodIcon(method),
                text: method.displayName,
                isSelected: selection == method
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(method.displayName)
        .accessibilityAddTraits(selection == method ? .isSelected : [])
        .accessibilityHint("Sets connection type to \(method.displayName)")
    }

    @ViewBuilder
    private var moreTile: some View {
        let selectedSecondary = Self.secondary.contains(selection) ? selection : nil
        Button {
            showingMoreSheet = true
        } label: {
            if let method = selectedSecondary {
                tileLabel(
                    icon: DS.touchMethodIcon(method),
                    text: method.displayName,
                    isSelected: true
                )
            } else {
                tileLabel(
                    icon: "ellipsis.circle.fill",
                    text: "More",
                    isSelected: false
                )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            selectedSecondary.map { "More, currently \($0.displayName)" } ?? "More connection types"
        )
        .accessibilityAddTraits(selectedSecondary != nil ? .isSelected : [])
        .accessibilityHint("Opens picker with FaceTime, Email, and Other")
    }

    private func tileLabel(icon: String, text: String, isSelected: Bool) -> some View {
        VStack(spacing: DS.Spacing.xs) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(isSelected ? DS.Colors.accent : DS.Colors.primaryText)
            // Two lines and a growing tile, so "In person" is not clipped to
            // "In p..." at large Dynamic Type on narrow phones (#369).
            // Primary text keeps the selected label readable in dark mode.
            Text(text)
                .font(DS.Typography.caption)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(DS.Colors.primaryText)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Spacing.sm)
        // Filled tint plus a hairline accent edge so "selected" reads as
        // chosen, not disabled, in light and dark (#369).
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.sm)
                .fill(isSelected ? DS.Colors.accent.opacity(0.15) : Color.clear)
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: DS.Radius.sm)
                    .strokeBorder(DS.Colors.accent, lineWidth: 1)
            }
        }
    }

    @ViewBuilder
    private var moreSheetContent: some View {
        NavigationStack {
            List {
                ForEach(Self.secondary, id: \.self) { method in
                    Button {
                        selection = method
                        showingMoreSheet = false
                    } label: {
                        HStack {
                            Image(systemName: DS.touchMethodIcon(method))
                                .font(.body)
                                .frame(width: 24)
                                .foregroundStyle(DS.Colors.secondaryText)
                            Text(method.displayName)
                                .foregroundStyle(Color.primary)
                            Spacer()
                            if selection == method {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(DS.Colors.accent)
                            }
                        }
                    }
                    .accessibilityLabel(method.displayName)
                    .accessibilityAddTraits(selection == method ? .isSelected : [])
                    .accessibilityHint("Sets connection type to \(method.displayName)")
                }
            }
            .navigationTitle("More")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showingMoreSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
