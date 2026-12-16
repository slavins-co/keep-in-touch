//
//  ErrorToast.swift
//  KeepInTouch
//
//  Created by Claude on 2/24/26.
//

import Combine
import SwiftUI

@MainActor
final class ErrorToastManager: ObservableObject {
    static let shared = ErrorToastManager()

    @Published var currentError: AppError?

    /// Speaks the error to VoiceOver. Replaced in tests.
    var announce: @MainActor (String) -> Void = AccessibilityAnnouncer.post

    /// How long the error stays up. VoiceOver users need time to hear it and
    /// reach the dismiss button.
    static func displayDuration(voiceOverRunning: Bool) -> TimeInterval {
        voiceOverRunning ? 10 : DS.Timing.errorToastSeconds
    }

    func show(_ error: AppError) {
        currentError = error
        announce(error.message)
        let duration = Self.displayDuration(voiceOverRunning: UIAccessibility.isVoiceOverRunning)
        Task {
            try? await Task.sleep(for: .seconds(duration))
            if currentError?.id == error.id {
                currentError = nil
            }
        }
    }

    func dismiss() {
        currentError = nil
    }
}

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

struct ErrorToastModifier: ViewModifier {
    @ObservedObject var manager = ErrorToastManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let error = manager.currentError {
                    HStack(spacing: DS.Spacing.sm) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.white)
                        Text(error.message)
                            .font(DS.Typography.metadata)
                            .foregroundStyle(.white)
                        Spacer()
                        Button {
                            manager.dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .foregroundStyle(.white.opacity(0.7))
                                .frame(minWidth: DS.Spacing.tapTarget, minHeight: DS.Spacing.tapTarget)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Dismiss")
                    }
                    .padding(DS.Spacing.md)
                    .background(DS.Colors.destructive)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.sm)
                    .transition(MotionPolicy.transition(edge: .top, reduceMotion: reduceMotion))
                }
            }
            // On the container, not inside the `if let`, so the exit animates too.
            .motion(.easeInOut(duration: 0.3), value: manager.currentError?.id, fadeWhenReduced: true)
    }
}

extension View {
    func errorToast() -> some View {
        modifier(ErrorToastModifier())
    }
}
