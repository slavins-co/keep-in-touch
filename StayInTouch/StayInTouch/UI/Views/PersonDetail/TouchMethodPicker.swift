//
//  TouchMethodPicker.swift
//  KeepInTouch
//
//  Created by Codex on 5/17/26.
//

import SwiftUI

/// Picker for the touch method, used by the log, edit and bulk log sheets
/// (P14). Text, Call and In person are content-sized choices: an outline
/// glyph over the word, selection shown by ink plus a check, no box. "More"
/// is a menu of FaceTime, Email and Other (one sheet at a time); a chosen
/// secondary method shows on that choice. From `isAccessibilitySize` the
/// choices become full-width rows with the glyph and word on one line.
struct TouchMethodPicker: View {
    @Binding var selection: TouchMethod

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let primary: [TouchMethod] = [.text, .call, .irl]
    static let secondary: [TouchMethod] = [.facetime, .email, .other]

    private static let target: CGFloat = 44
    private static let moreSymbol = "ellipsis.circle"

    private var selectedSecondary: TouchMethod? {
        Self.secondary.contains(selection) ? selection : nil
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            rowsLayout
        } else {
            // The rows also take over when the four choices don't fit one
            // line (a narrow phone at XXX Large with Bold Text).
            ViewThatFits(in: .horizontal) {
                compactLayout
                rowsLayout
            }
        }
    }

    /// Content-sized choices on one line.
    private var compactLayout: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Self.primary, id: \.self) { method in
                Button {
                    selection = method
                } label: {
                    choice(method.displayName, DS.touchMethodIcon(method), isSelected: selection == method)
                }
                .buttonStyle(.borderless)
                .modifier(MethodAccessibility(method: method, isSelected: selection == method))
                Spacer(minLength: 12)
            }
            Menu {
                moreItems
            } label: {
                choice(moreWord, moreSymbol, isSelected: selectedSecondary != nil)
            }
            .buttonStyle(.borderless)
            .modifier(MoreAccessibility(selected: selectedSecondary))
        }
        .padding(.vertical, DS.Spacing.xs)
    }

    /// Full-width rows, glyph and word on one line.
    private var rowsLayout: some View {
        VStack(spacing: 0) {
            ForEach(Self.primary, id: \.self) { method in
                Button {
                    selection = method
                } label: {
                    row(method.displayName, DS.touchMethodIcon(method), isSelected: selection == method)
                }
                .buttonStyle(.borderless)
                .modifier(MethodAccessibility(method: method, isSelected: selection == method))
                Divider()
            }
            Menu {
                moreItems
            } label: {
                row(moreWord, moreSymbol, isSelected: selectedSecondary != nil, isMenu: true)
            }
            .buttonStyle(.borderless)
            .modifier(MoreAccessibility(selected: selectedSecondary))
        }
    }

    private var moreWord: String { selectedSecondary?.displayName ?? "More" }
    private var moreSymbol: String { selectedSecondary.map(DS.touchMethodIcon) ?? Self.moreSymbol }

    @ViewBuilder
    private var moreItems: some View {
        ForEach(Self.secondary, id: \.self) { method in
            Button {
                selection = method
            } label: {
                Label(method.displayName, systemImage: selection == method ? "checkmark" : DS.touchMethodIcon(method))
            }
        }
    }

    /// Outline glyph over the word; selection is ink plus a check.
    private func choice(_ word: String, _ symbol: String, isSelected: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(minHeight: 26)
            HStack(spacing: 3) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                }
                Text(word)
                    .font(DS.Typography.meta.weight(isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .foregroundStyle(isSelected ? DS.Colors.ink : DS.Colors.primaryText)
        .frame(minWidth: Self.target, minHeight: Self.target)
        .contentShape(.rect)
    }

    /// A full-width row at accessibility sizes: glyph and word on one line.
    private func row(_ word: String, _ symbol: String, isSelected: Bool, isMenu: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Label(word, systemImage: symbol)
                .font(DS.Typography.body.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? DS.Colors.ink : DS.Colors.primaryText)
            Spacer(minLength: 8)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(DS.Typography.body.weight(.semibold))
                    .foregroundStyle(DS.Colors.ink)
            } else if isMenu {
                Image(systemName: "chevron.up.chevron.down")
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Self.target, alignment: .leading)
        .contentShape(.rect)
    }
}

private struct MethodAccessibility: ViewModifier {
    let method: TouchMethod
    let isSelected: Bool

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(method.displayName)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityHint("Sets connection type to \(method.displayName)")
    }
}

private struct MoreAccessibility: ViewModifier {
    let selected: TouchMethod?

    func body(content: Content) -> some View {
        content
            .accessibilityLabel(selected.map { "More, currently \($0.displayName)" } ?? "More connection types")
            .accessibilityAddTraits(selected != nil ? .isSelected : [])
            .accessibilityHint("Shows FaceTime, Email and Other")
    }
}
