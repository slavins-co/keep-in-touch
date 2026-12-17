//
//  Toast.swift
//  KeepInTouch
//
//  One toast for success, Undo and error (#452, P7; DESIGN.md Layout >
//  Toasts). `ToastCenter.shared` owns one queue; `.toastHost()` draws it.
//  Several screens mount a host because an overlay can't reach over a sheet
//  or a full-screen cover (tasks/lessons.md), but only the most recently
//  appeared host draws, so a toast is never shown twice.
//

import Combine
import SwiftUI

// MARK: - Model

struct Toast: Identifiable, Equatable, Sendable {
    enum Kind: Sendable {
        case success, error
    }

    let id: UUID
    let kind: Kind
    let message: String
    let actionTitle: String?

    init(kind: Kind, message: String, actionTitle: String? = nil, id: UUID = UUID()) {
        self.id = id
        self.kind = kind
        self.message = message
        self.actionTitle = actionTitle
    }

    var hasAction: Bool { actionTitle != nil }

    /// P39: an error toast arriving gives the error haptic; a success toast
    /// (its write already gave its own feedback) and a toast closing don't.
    static func firesErrorHaptic(_ toast: Toast?) -> Bool {
        toast?.kind == .error
    }

    /// What VoiceOver hears when the toast appears: the message, then the action.
    var announcement: String {
        actionTitle.map { "\(message). \($0)" } ?? message
    }
}

/// A user-facing failure shown as an error toast.
struct AppError: Identifiable {
    let id = UUID()
    let message: String

    static func saveFailed(_ context: String) -> AppError {
        AppError(message: "Couldn't save changes. Please try again.")
    }

    static func deleteFailed(_ context: String) -> AppError {
        AppError(message: "Couldn't delete. Please try again.")
    }

    static func loadFailed(_ context: String) -> AppError {
        AppError(message: "Couldn't load data.")
    }
}

// MARK: - Queue

/// The queue rule, kept pure so it can be tested without timers or views.
/// A new toast replaces a plain one. A toast with an action (Undo, "Forgot
/// someone?") is never replaced during its window: anything arriving then
/// waits and shows when it ends.
struct ToastQueue {
    private(set) var current: Toast?
    private(set) var waiting: [Toast] = []

    /// Returns true when `toast` is now on screen, false when it waits.
    @discardableResult
    mutating func enqueue(_ toast: Toast) -> Bool {
        guard let current, current.hasAction else {
            self.current = toast
            return true
        }
        // A plain toast already waiting would be replaced the moment this one
        // showed, so it goes now. Toasts with an action keep their place.
        waiting.removeAll { !$0.hasAction }
        waiting.append(toast)
        return false
    }

    /// Ends `id` if it is on screen and returns the toast that replaces it.
    /// A stale id (a toast already replaced) changes nothing.
    @discardableResult
    mutating func finish(_ id: UUID) -> Toast? {
        guard current?.id == id else { return nil }
        current = waiting.isEmpty ? nil : waiting.removeFirst()
        return current
    }

    /// Takes a waiting toast out of line. Returns whether it was waiting.
    @discardableResult
    mutating func removeWaiting(_ id: UUID) -> Bool {
        let before = waiting.count
        waiting.removeAll { $0.id == id }
        return waiting.count != before
    }

    mutating func removeAll() {
        current = nil
        waiting = []
    }
}

// MARK: - Center

@MainActor
final class ToastCenter: ObservableObject {
    static let shared = ToastCenter()

    @Published private(set) var current: Toast?
    /// Hosts on screen, in the order they appeared. Only the last one draws.
    @Published private(set) var hosts: [UUID] = []

    private var queue = ToastQueue()
    private var actions: [UUID: () -> Void] = [:]
    private var timer: Task<Void, Never>?

    /// Speaks the toast to VoiceOver. Replaced in tests.
    var announce: @MainActor (String) -> Void = AccessibilityAnnouncer.post
    /// Replaced in tests.
    var isVoiceOverRunning: @MainActor () -> Bool = { UIAccessibility.isVoiceOverRunning }

    /// How long a success toast stays up. VoiceOver users need time to find
    /// and activate the action, so a toast with an action stays longer then.
    static func displayDuration(hasAction: Bool, voiceOverRunning: Bool) -> TimeInterval {
        hasAction && voiceOverRunning ? 10 : DS.Timing.undoBannerSeconds
    }

    /// How long an error stays up. VoiceOver users need time to hear it and
    /// reach the close button.
    static func errorDisplayDuration(voiceOverRunning: Bool) -> TimeInterval {
        voiceOverRunning ? 10 : DS.Timing.errorToastSeconds
    }

    static func displayDuration(for toast: Toast, voiceOverRunning: Bool) -> TimeInterval {
        switch toast.kind {
        case .success: displayDuration(hasAction: toast.hasAction, voiceOverRunning: voiceOverRunning)
        case .error: errorDisplayDuration(voiceOverRunning: voiceOverRunning)
        }
    }

    // MARK: Showing

    /// A success toast, optionally with one action that fires before it closes.
    /// Call only after the write it reports has succeeded (I2).
    /// Returns the toast's id, for `withdraw(_:)`.
    @discardableResult
    func show(_ message: String, actionTitle: String? = nil, onAction: (() -> Void)? = nil) -> UUID {
        let toast = Toast(kind: .success, message: message, actionTitle: actionTitle)
        if let onAction, actionTitle != nil { actions[toast.id] = onAction }
        enqueue(toast)
        return toast.id
    }

    /// Takes back a toast that no longer applies, on screen or waiting.
    /// An id that already ended changes nothing.
    func withdraw(_ id: UUID) {
        if current?.id == id {
            finish(id)
        } else if queue.removeWaiting(id) {
            actions[id] = nil
        }
    }

    func showError(_ error: AppError) {
        enqueue(Toast(kind: .error, message: error.message))
    }

    /// Runs the current toast's action, then closes it.
    func fireAction() {
        guard let toast = current else { return }
        let handler = actions[toast.id]
        finish(toast.id)
        handler?()
    }

    /// Closes the current toast; a waiting one shows next.
    func dismiss() {
        guard let toast = current else { return }
        finish(toast.id)
    }

    /// Clears the toast and everything waiting. For tests and previews.
    func reset() {
        timer?.cancel()
        timer = nil
        queue.removeAll()
        actions = [:]
        current = nil
    }

    // MARK: Hosts

    func registerHost(_ id: UUID) {
        hosts.removeAll { $0 == id }
        hosts.append(id)
    }

    func unregisterHost(_ id: UUID) {
        hosts.removeAll { $0 == id }
    }

    func isActiveHost(_ id: UUID) -> Bool {
        hosts.last == id
    }

    // MARK: Private

    private func enqueue(_ toast: Toast) {
        let replaced = queue.current
        guard queue.enqueue(toast) else { return }
        if let replaced { actions[replaced.id] = nil }
        present(toast)
    }

    private func finish(_ id: UUID) {
        actions[id] = nil
        let next = queue.finish(id)
        current = queue.current
        timer?.cancel()
        timer = nil
        if let next { present(next) }
    }

    /// Puts `toast` on screen, announces it and starts its timer. A toast's
    /// window starts when it shows, not when it was queued.
    private func present(_ toast: Toast) {
        current = toast
        announce(toast.announcement)
        let duration = Self.displayDuration(for: toast, voiceOverRunning: isVoiceOverRunning())
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled, let self, self.current?.id == toast.id else { return }
            self.finish(toast.id)
        }
    }
}

// MARK: - Placement

enum ToastPlacement {
    /// At the bottom, `inset` above the host's bottom safe area (the tab
    /// bar, or a bottom bar the host sits inside).
    case bottom(CGFloat)
    /// At the top, `inset` below the host's top safe area (onboarding, where
    /// the bottom holds the step's button).
    case top(CGFloat)

    /// 8 pt above the tab bar or the bar the host sits inside.
    static let standard = ToastPlacement.bottom(DS.Spacing.sm)

    var edge: Edge {
        switch self {
        case .bottom: .bottom
        case .top: .top
        }
    }

    var inset: CGFloat {
        switch self {
        case .bottom(let inset), .top(let inset): inset
        }
    }

    var alignment: Alignment {
        edge == .bottom ? .bottom : .top
    }
}

// MARK: - Host

struct ToastHostModifier: ViewModifier {
    let placement: ToastPlacement
    @ObservedObject private var center = ToastCenter.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hostID = UUID()

    init(placement: ToastPlacement) {
        self.placement = placement
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: placement.alignment) {
                if let toast = center.current, center.isActiveHost(hostID) {
                    ToastView(
                        toast: toast,
                        onAction: { center.fireAction() },
                        onClose: { center.dismiss() }
                    )
                    .padding(placement.edge == .bottom ? .bottom : .top, placement.inset)
                    .transition(MotionPolicy.transition(edge: placement.edge, reduceMotion: reduceMotion))
                }
            }
            // On the container, not inside the `if let`, so the exit animates too.
            .motion(Motion.standard, value: center.current?.id, fadeWhenReduced: true)
            // Only the host that draws the toast plays its haptic (P39).
            .sensoryFeedback(.error, trigger: center.current?.id) { _, _ in
                center.isActiveHost(hostID) && Toast.firesErrorHaptic(center.current)
            }
            .onAppear { center.registerHost(hostID) }
            .onDisappear { center.unregisterHost(hostID) }
    }
}

extension View {
    /// Draws `ToastCenter.shared` over this view. Mount it where the toast
    /// should appear: each tab's content (so it clears the tab bar), person
    /// detail (inside its Log bar), sheets and covers that can raise an error.
    func toastHost(_ placement: ToastPlacement = .standard) -> some View {
        modifier(ToastHostModifier(placement: placement))
    }
}

// MARK: - View

/// Neutral material surface, message in the text color, an outline symbol in
/// `secondaryText`, the action in ink, a 44 pt close. At accessibility sizes
/// the message comes first, then the action, then close, at full width.
struct ToastView: View {
    /// A capsule can't hold two lines at accessibility sizes.
    static let cornerRadius: CGFloat = 22

    let toast: Toast
    var onAction: () -> Void = {}
    var onClose: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var typeSize

    private var symbol: String {
        switch toast.kind {
        case .success: "checkmark.circle"
        case .error: "exclamationmark.triangle"
        }
    }

    var body: some View {
        SwiftUI.Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(Text(Image(systemName: symbol)).foregroundStyle(DS.Colors.secondaryText)) \(toast.message)")
                        .font(DS.Typography.meta)
                        .foregroundStyle(DS.Colors.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, DS.Spacing.md)
                        .padding(.trailing, DS.Spacing.md)
                        .accessibilityLabel(toast.message)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 0) {
                            actionButton
                            Spacer(minLength: DS.Spacing.sm)
                            closeButton
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            actionButton
                            closeButton
                        }
                    }
                }
            } else {
                // One row when the message fits on one line beside the action;
                // otherwise the action moves under the message, so the message
                // never squeezes beside a fixed-width action.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        symbolView
                        message.lineLimit(1)
                        Spacer(minLength: 0)
                        actionButton
                        closeButton
                    }
                    HStack(alignment: .top, spacing: 10) {
                        symbolView.padding(.top, DS.Spacing.md)
                        VStack(alignment: .leading, spacing: 0) {
                            message
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, DS.Spacing.md)
                                .padding(.bottom, toast.hasAction ? 0 : DS.Spacing.md)
                            actionButton
                        }
                        Spacer(minLength: 0)
                        closeButton
                    }
                }
            }
        }
        .padding(.leading, DS.Spacing.lg)
        .padding(.trailing, DS.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: Self.cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Self.cornerRadius)
                .strokeBorder(Color(.separator), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, DS.Spacing.lg)
        .accessibilityElement(children: .contain)
    }

    private var message: some View {
        Text(toast.message)
            .font(DS.Typography.meta)
            .foregroundStyle(DS.Colors.primaryText)
    }

    private var symbolView: some View {
        Image(systemName: symbol)
            .font(DS.Typography.meta)
            .foregroundStyle(DS.Colors.secondaryText)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var actionButton: some View {
        if let actionTitle = toast.actionTitle {
            Button(action: onAction) {
                Text(actionTitle)
                    .font(DS.Typography.meta.weight(.semibold))
                    .foregroundStyle(DS.Colors.ink)
                    .frame(minHeight: DS.Spacing.tapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(DS.Typography.meta.weight(.semibold))
                .foregroundStyle(DS.Colors.secondaryText)
                .frame(minWidth: DS.Spacing.tapTarget, minHeight: DS.Spacing.tapTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dismiss")
    }
}
