//
//  SuccessToast.swift
//  KeepInTouch
//

import Combine
import SwiftUI

/// Transient toast shown after a successful action. Optional `actionTitle`
/// surfaces a chip ("Forgot someone?") that fires `onAction` before
/// dismiss. Auto-dismisses after 5 seconds.
@MainActor
final class SuccessToastManager: ObservableObject {
    static let shared = SuccessToastManager()

    struct Payload: Equatable {
        let id: UUID
        let message: String
        let actionTitle: String?

        init(message: String, actionTitle: String? = nil) {
            self.id = UUID()
            self.message = message
            self.actionTitle = actionTitle
        }
    }

    @Published var current: Payload?

    /// `onAction` is stored alongside the payload so the View can fire it
    /// without making the modifier generic. Cleared on dismiss.
    private var actionHandler: (() -> Void)?

    /// Speaks the toast to VoiceOver. Replaced in tests.
    var announce: @MainActor (String) -> Void = AccessibilityAnnouncer.post

    /// How long a toast stays up. VoiceOver users need time to find and
    /// activate the action, so a toast with an action stays longer then.
    static func displayDuration(hasAction: Bool, voiceOverRunning: Bool) -> TimeInterval {
        hasAction && voiceOverRunning ? 10 : 5
    }

    func show(_ message: String, actionTitle: String? = nil, onAction: (() -> Void)? = nil) {
        let payload = Payload(message: message, actionTitle: actionTitle)
        current = payload
        actionHandler = onAction
        announce(actionTitle.map { "\(message). \($0)" } ?? message)
        let duration = Self.displayDuration(
            hasAction: actionTitle != nil,
            voiceOverRunning: UIAccessibility.isVoiceOverRunning
        )

        Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard let self else { return }
            if self.current?.id == payload.id {
                self.current = nil
                self.actionHandler = nil
            }
        }
    }

    func fireAction() {
        let handler = actionHandler
        current = nil
        actionHandler = nil
        handler?()
    }

    func dismiss() {
        current = nil
        actionHandler = nil
    }
}

struct SuccessToastModifier: ViewModifier {
    @ObservedObject var manager = SuccessToastManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let payload = manager.current {
                    toast(payload: payload)
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.top, DS.Spacing.sm)
                        .transition(MotionPolicy.transition(edge: .top, reduceMotion: reduceMotion))
                }
            }
            .motion(.easeInOut(duration: 0.3), value: manager.current?.id, fadeWhenReduced: true)
    }

    private func toast(payload: SuccessToastManager.Payload) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(DS.Colors.onInk)
            Text(payload.message)
                .font(DS.Typography.metadata)
                .foregroundStyle(DS.Colors.onInk)
            Spacer()
            if let actionTitle = payload.actionTitle {
                Button {
                    manager.fireAction()
                } label: {
                    Text(actionTitle)
                        .font(DS.Typography.metadata.weight(.semibold))
                        .foregroundStyle(DS.Colors.onInk)
                        .lineLimit(1)
                        // fixedSize forces the chip to size to its content
                        // so "Forgot someone?" can't wrap to two lines.
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, DS.Spacing.sm)
                        .padding(.vertical, DS.Spacing.xs)
                        .background(DS.Colors.onInk.opacity(0.2))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(actionTitle)
            }
            Button {
                manager.dismiss()
            } label: {
                Image(systemName: "xmark")
                    .foregroundStyle(DS.Colors.onInk)
            }
            .accessibilityLabel("Dismiss")
        }
        .padding(DS.Spacing.md)
        .background(DS.Colors.ink)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
    }
}

extension View {
    func successToast() -> some View {
        modifier(SuccessToastModifier())
    }
}
