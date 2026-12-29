//
//  PersonQuickActionsBar.swift
//  KeepInTouch
//

import SwiftUI

/// Quick actions as ink labels sized to their content, 28 pt apart, with
/// 44 pt targets; stacked full width at accessibility sizes (P18, #462).
/// Off actions turn secondaryText, and one line says why.
struct PersonQuickActionsBar: View {
    @ObservedObject var viewModel: PersonDetailViewModel
    var onQuickAction: (QuickActionType) -> Void
    var onMessageWith: (PreferredMessenger) -> Void
    var onFaceTime: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var actionsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.block))
    }

    /// Why some or all quick actions are off, or nil when none are. A
    /// contact that is unavailable (I4) or not linked says so in its own block above.
    /// Nothing is known to be missing until the Contacts fetch succeeds.
    nonisolated static func unavailableReason(
        hasPhone: Bool,
        hasEmail: Bool,
        contactUnavailable: Bool,
        contactInfoLoaded: Bool = true
    ) -> String? {
        if contactUnavailable || !contactInfoLoaded { return nil }
        switch (hasPhone, hasEmail) {
        case (true, true): return nil
        case (false, false): return "No phone number or email in Contacts."
        case (false, true): return "No phone number in Contacts."
        case (true, false): return "No email in Contacts."
        }
    }

    var body: some View {
        // A failed quick action reports through the toast (#452), not inline.
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            actionsLayout {
                messageActionCard
                callActionCard
                emailActionCard
            }
            .buttonStyle(.plain)
            .menuStyle(.button)
            .menuIndicator(.hidden)

            if let reason = Self.unavailableReason(
                hasPhone: hasPhone, hasEmail: hasEmail,
                contactUnavailable: isContactUnavailable || viewModel.needsContactLink,
                contactInfoLoaded: viewModel.contactInfoLoaded
            ) {
                Text(reason)
                    .font(DS.Typography.meta)
                    .foregroundStyle(DS.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Private

    private var isContactUnavailable: Bool {
        viewModel.person.contactUnavailable
    }

    private var hasPhone: Bool {
        viewModel.phone != nil || !viewModel.phoneNumbers.isEmpty
    }

    private var hasEmail: Bool {
        viewModel.email != nil || !viewModel.emailAddresses.isEmpty
    }

    /// Unavailable contacts can't be reached at all (I4).
    private var canPhone: Bool { hasPhone && !isContactUnavailable }
    private var canEmail: Bool { hasEmail && !isContactUnavailable }

    private var messengerOptions: [PreferredMessenger] {
        viewModel.availableMessengers
    }

    // MARK: - Email card (plain button, no menu)

    private var emailActionCard: some View {
        actionCardButton(
            icon: Symbols.email,
            label: "Email",
            enabled: canEmail,
            hint: "Emails this contact",
            disabledHint: "No email in Contacts"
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
            actionCardLabel(icon: Symbols.phone, label: "Call", badgeVisible: false, enabled: canPhone)
        } primaryAction: {
            onQuickAction(.call)
        }
        .disabled(!canPhone)
        .accessibilityLabel(canPhone ? "Call" : "Call, unavailable")
        .accessibilityHint(canPhone ? "Calls this contact" : disabledHint(missing: "No phone number in Contacts"))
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
            actionCardLabel(icon: Symbols.message, label: label, badgeVisible: badgeVisible, enabled: canPhone)
        } primaryAction: {
            onQuickAction(.message)
        }
        .disabled(!canPhone)
        .accessibilityLabel(canPhone ? label : "\(label), unavailable")
        .accessibilityHint(canPhone ? resolved.actionHint : disabledHint(missing: "No phone number in Contacts"))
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
            actionCardLabel(icon: icon, label: label, badgeVisible: false, enabled: enabled)
        }
        .accessibilityLabel(enabled ? label : "\(label), unavailable")
        .accessibilityHint(enabled ? hint : self.disabledHint(missing: disabledHint))
        .disabled(!enabled)
    }

    /// Why an action is off, for VoiceOver.
    private func disabledHint(missing: String) -> String {
        if isContactUnavailable { return "Contact unavailable" }
        return viewModel.needsContactLink ? "Not linked to Contacts" : missing
    }

    /// The outline glyph and word in ink (secondaryText when off), plus a
    /// dot when a messenger preference is set. Used as a Button's content
    /// (Email) or a Menu's label (Call, Message).
    private func actionCardLabel(
        icon: String,
        label: String,
        badgeVisible: Bool,
        enabled: Bool
    ) -> some View {
        Label {
            Text(label)
        } icon: {
            Image(systemName: icon)
                .overlay(alignment: .topTrailing) {
                    if badgeVisible {
                        Circle()
                            .fill(DS.Colors.ink)
                            .frame(width: 6, height: 6)
                            .offset(x: 4, y: -2)
                            .accessibilityHidden(true)
                    }
                }
        }
        .font(DS.Typography.sectionLabel)
        .foregroundStyle(enabled ? DS.Colors.ink : DS.Colors.secondaryText)
        .frame(
            maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil,
            minHeight: DS.Spacing.tapTarget,
            alignment: .leading
        )
        .contentShape(.rect)
    }
}
