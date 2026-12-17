//
//  SelectionActionBar.swift
//  KeepInTouch
//
//  The select-mode commit bar (P12, #457): one full-width ink capsule,
//  "Log a connection (3)", in a system bottom bar above the tab bar. Done
//  in the toolbar is the only exit. With nothing selected the bar says
//  "Select people to log" instead of showing a dead button. While
//  "Forgot someone?" edits the last batch (I7), "Editing last batch" leads
//  the bar and the capsule says "Save changes (2)".
//

import SwiftUI

struct SelectionActionBar: View {
    let count: Int
    var isEditingBatch: Bool = false
    let onCommit: () -> Void

    // MARK: Words

    nonisolated static let emptyPrompt = "Select people to log"
    nonisolated static let batchEditSubtitle = "Editing last batch"

    /// The capsule's label, or nil when nothing is selected (the bar then
    /// shows `emptyPrompt`).
    nonisolated static func commitTitle(count: Int, isEditingBatch: Bool) -> String? {
        guard count > 0 else { return nil }
        return "\(verb(isEditingBatch)) (\(count))"
    }

    nonisolated static func commitAccessibilityLabel(count: Int, isEditingBatch: Bool) -> String {
        "\(verb(isEditingBatch)) with \(count) \(count == 1 ? "person" : "people")"
    }

    /// "Save changes" while editing the last batch, so the mode is plain.
    private nonisolated static func verb(_ isEditingBatch: Bool) -> String {
        isEditingBatch ? "Save changes" : "Log a connection"
    }

    // MARK: Body

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if isEditingBatch {
                Label(Self.batchEditSubtitle, systemImage: "person.crop.circle.badge.plus")
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let title = Self.commitTitle(count: count, isEditingBatch: isEditingBatch) {
                commitButton(title)
            } else {
                Text(Self.emptyPrompt)
                    .font(DS.Typography.body)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: Self.capsuleHeight)
            }
        }
        .padding(.horizontal, DS.Spacing.xxl)
        .padding(.vertical, DS.Spacing.sm)
    }

    /// The height of a large capsule with one line, so the empty prompt
    /// holds the same room and the bar doesn't jump on the first tap.
    private static let capsuleHeight: CGFloat = 50

    private func commitButton(_ title: String) -> some View {
        Button(action: onCommit) {
            Text(title)
                .font(DS.Typography.button)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(DS.Colors.ink)
        .onInkProminentLabel()
        .accessibilityLabel(Self.commitAccessibilityLabel(count: count, isEditingBatch: isEditingBatch))
    }
}

extension View {
    /// Pins the commit bar to the bottom of a tab's content while select
    /// mode is on, in `safeAreaBar` so the list gets the system scroll edge
    /// effect behind it. The tab bar stays below it (P12 option 1).
    func selectionCommitBar(_ coordinator: SelectionCoordinator, onCommit: @escaping () -> Void) -> some View {
        modifier(SelectionCommitBarModifier(coordinator: coordinator, onCommit: onCommit))
    }
}

private struct SelectionCommitBarModifier: ViewModifier {
    @ObservedObject var coordinator: SelectionCoordinator
    let onCommit: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .safeAreaBar(edge: .bottom) {
                if coordinator.isSelectMode {
                    SelectionActionBar(
                        count: coordinator.count,
                        isEditingBatch: coordinator.isEditingBatch,
                        onCommit: onCommit
                    )
                    .transition(MotionPolicy.transition(edge: .bottom, reduceMotion: reduceMotion))
                }
            }
            .motion(Motion.quick, value: coordinator.isSelectMode, fadeWhenReduced: true)
    }
}
