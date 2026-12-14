//
//  PersonQuickActionsBar.swift
//  KeepInTouch
//

import SwiftUI

struct PersonQuickActionsBar: View {
    @ObservedObject var viewModel: PersonDetailViewModel
    var onQuickAction: (QuickActionType) -> Void
    var onMessageWith: (PreferredMessenger) -> Void
    var onFaceTime: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Three equal actions in a row (#407); stacked full width at
    /// accessibility text sizes so labels never truncate.
    private var actionsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: DS.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
    }

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            actionsLayout {
                messageActionCard
                callActionCard
                emailActionCard
            }
            .buttonStyle(.bordered)
            .menuStyle(.button)
            .controlSize(.large)

            if let message = viewModel.quickActionMessage {
                Text(message)
                    .font(DS.Typography.metadata)
                    .foregroundStyle(DS.Colors.secondaryText)
            }
        }
        .padding(.vertical, DS.Spacing.md)
    }

    // MARK: - Private

    private var hasPhone: Bool {
        viewModel.phone != nil || !viewModel.phoneNumbers.isEmpty
    }

    private var hasEmail: Bool {
        viewModel.email != nil || !viewModel.emailAddresses.isEmpty
    }

    private var messengerOptions: [PreferredMessenger] {
        viewModel.availableMessengers
    }

    // MARK: - Email card (plain button, no menu)

    private var emailActionCard: some View {
        actionCardButton(
            icon: Symbols.email,
            label: "Email",
            enabled: hasEmail,
            hint: "Emails this contact",
            disabledHint: "No email address on file"
        ) {
            onQuickAction(.email)
        }
    }

    // MARK: - Call card — tap dials, long-press shows FaceTime
    //
    // Uses `Menu(content:label:primaryAction:)` — Apple's documented pattern
    // for "tap performs primary action, long-press shows menu." This bypasses
    // the SwiftUI quirk where `.contextMenu` on a Button with a custom
    // ButtonStyle has unreliable long-press recognition.

    @ViewBuilder
    private var callActionCard: some View {
        Menu {
            if hasPhone && !viewModel.isPreview {
                Button {
                    onQuickAction(.call)
                } label: {
                    Label("Phone", systemImage: Symbols.phone)
                }
                Button {
                    onFaceTime()
                } label: {
                    Label("FaceTime", systemImage: Symbols.video)
                }
            }
        } label: {
            actionCardLabel(icon: Symbols.phone, label: "Call", badgeVisible: false)
        } primaryAction: {
            onQuickAction(.call)
        }
        .disabled(!hasPhone)
        .accessibilityLabel(hasPhone ? "Call" : "Call, unavailable")
        .accessibilityHint(hasPhone ? "Calls this contact" : "No phone number on file")
    }

    // MARK: - Message card — tap routes via resolved messenger, long-press picks one
    //
    // Same Menu(primaryAction:) pattern. Badge indicates a sticky preference.
    // Accessibility hint is messenger-specific (avoids "WhatsApps this contact").

    @ViewBuilder
    private var messageActionCard: some View {
        let resolved = viewModel.resolvedMessenger
        let label = resolved == .iMessage ? "Message" : resolved.displayName
        let badgeVisible = viewModel.person.preferredMessenger != nil

        Menu {
            if !viewModel.isPreview {
                ForEach(messengerOptions, id: \.self) { messenger in
                    Button {
                        onMessageWith(messenger)
                    } label: {
                        Label(messenger.displayName, systemImage: messenger.iconName)
                    }
                }
            }
        } label: {
            actionCardLabel(icon: Symbols.message, label: label, badgeVisible: badgeVisible)
        } primaryAction: {
            onQuickAction(.message)
        }
        .disabled(!hasPhone)
        .accessibilityLabel(hasPhone ? label : "\(label), unavailable")
        .accessibilityHint(hasPhone ? resolved.actionHint : "No phone number on file")
    }

    // MARK: - Action card primitives

    /// Plain Button-based action card (used by Email which has no menu).
    private func actionCardButton(
        icon: String,
        label: String,
        enabled: Bool,
        hint: String,
        disabledHint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            actionCardLabel(icon: icon, label: label, badgeVisible: false)
        }
        .accessibilityLabel(enabled ? label : "\(label), unavailable")
        .accessibilityHint(enabled ? hint : disabledHint)
        .disabled(!enabled)
    }

    /// Visual presentation of the action (symbol over label, plus a dot
    /// when a messenger preference is set). Used as a Button's content
    /// (Email) or a Menu's label (Call, Message); the system `.bordered`
    /// style draws the button.
    private func actionCardLabel(
        icon: String,
        label: String,
        badgeVisible: Bool
    ) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
            : AnyLayout(VStackLayout(spacing: DS.Spacing.xs))
        return layout {
            Image(systemName: icon)
                .font(.title3)
                .overlay(alignment: .topTrailing) {
                    if badgeVisible {
                        Circle()
                            .fill(DS.Colors.accent)
                            .frame(width: 8, height: 8)
                            .offset(x: 6, y: -2)
                            .accessibilityHidden(true)
                    }
                }
            Text(label)
                .font(DS.Typography.contactCardMeta)
        }
        .frame(maxWidth: .infinity, minHeight: DS.Spacing.tapTarget)
    }
}
