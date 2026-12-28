//
//  OnboardingPreviews.swift
//  KeepInTouch
//
//  Design-audit previews for Onboarding (inventory O1-O24). One preview per
//  renderable state, named "Onboarding, O<n> <state>", in inventory order.
//  The real OnboardingFlowView runs on a real OnboardingViewModel; Contacts
//  access and the address book are injected closures, and each state is
//  reached by driving the view model's own methods.
//
//  Coverage notes:
//  - O1 (chrome) and O3 (Contacts pre-prompt) are the same render: one preview.
//  - O5 and O6 are the same render (denied variant shows both secondary actions).
//  - Skipped, see findings at the bottom: O7, O19, O23, O24.
//

#if DEBUG
import Contacts
import SwiftUI

// MARK: - Fixtures

private enum OnboardingFixtures {
    /// Apple's simulator sample people, "Mom", and the long fixture name.
    static var sampleContacts: [ContactSummary] {
        let names: [(String, String?)] = [
            ("Anna Haro", nil), ("Daniel Higgins Jr.", nil), ("David Taylor", nil), ("Hank M. Zakroff", nil),
            ("John Appleseed", nil), ("Kate Bell", nil), ("Mom", nil), (PreviewFixtures.longName, "Max"),
        ]
        return names.map { entry in
            ContactSummary(
                identifier: "fixture-\(entry.0)",
                displayName: entry.0,
                nickname: entry.1,
                initials: InitialsBuilder.initials(for: entry.0)
            )
        }
    }

    /// Sample people plus generated ones, `count` in total.
    static func contacts(count: Int) -> [ContactSummary] {
        let base = sampleContacts
        guard count > base.count else { return Array(base.prefix(count)) }
        let extra = (0..<(count - base.count)).map { i -> ContactSummary in
            let name = "Fixture Person \(String(format: "%03d", i + 1))"
            return ContactSummary(identifier: "fixture-gen-\(i)", displayName: name, initials: InitialsBuilder.initials(for: name))
        }
        return base + extra
    }
}

/// iOS 18 limited access; the app deploys to 17, where it never occurs.
private let limitedAccess: CNAuthorizationStatus = CNAuthorizationStatus(rawValue: 4) ?? .authorized

// MARK: - Stage

/// OnboardingFlowView on a fresh view model with injected Contacts, then
/// `drive` moves the flow to the state under test.
@MainActor
private struct OnboardingStage: View {
    @StateObject private var viewModel: OnboardingViewModel
    private let context: PreviewContext
    private let drive: @MainActor (OnboardingViewModel, PreviewContext) async -> Void

    init(
        context: PreviewContext,
        status: CNAuthorizationStatus = .authorized,
        contacts: [ContactSummary] = [],
        drive: @escaping @MainActor (OnboardingViewModel, PreviewContext) async -> Void = { _, _ in }
    ) {
        self.context = context
        self.drive = drive
        let stack = context.stack
        _viewModel = StateObject(wrappedValue: OnboardingViewModel(
            coreDataStack: stack,
            contactsAuthorizationStatus: { status },
            requestContactsAccess: { true },
            fetchContacts: { contacts },
            announce: { _ in }
        ))
    }

    var body: some View {
        OnboardingFlowView(viewModel: viewModel)
            .tint(DS.Colors.accent)
            .task { await drive(viewModel, context) }
    }
}

@MainActor
private func openPicker(_ model: OnboardingViewModel, _ context: PreviewContext) async {
    model.isPro = context.purchases.isPro
    model.goToContactsPermission()
    await model.requestContactsPermission()
}

@MainActor
private func select(_ model: OnboardingViewModel, count: Int) {
    model.updateSelection(Set(model.contacts.prefix(count).map(\.identifier)))
}

@MainActor
private func openRequired(_ model: OnboardingViewModel, _ context: PreviewContext) async {
    model.goToContactsPermission()
    model.skipContactsPermission()
}

@MainActor
private func openNotifications(_ model: OnboardingViewModel, _ context: PreviewContext) async {
    await openAnalytics(model, context)
    model.answerAnalytics(share: false)
}

@MainActor
private func openAnalytics(_ model: OnboardingViewModel, _ context: PreviewContext) async {
    await openRequired(model, context)
    model.continueWithoutContacts()
}

// MARK: - Previews

#Preview("Onboarding, O1 chrome: progress bar and back (also O3 Contacts pre-prompt)") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context) { model, _ in model.goToContactsPermission() }
    }
}

#Preview("Onboarding, O2 welcome") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context)
    }
}

#Preview("Onboarding, O4 Contacts required, not asked yet") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: .notDetermined, drive: openRequired)
    }
}

#Preview("Onboarding, O5 Contacts required, denied (also O6)") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: .denied, drive: openRequired)
    }
}

#Preview("Onboarding, O8 picker, empty address book") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: .authorized, contacts: [], drive: openPicker)
    }
}

#Preview("Onboarding, O9 picker, limited access, nothing shared") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: limitedAccess, contacts: [], drive: openPicker)
    }
}

#Preview("Onboarding, O10 picker, limited access with contacts") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: limitedAccess, contacts: OnboardingFixtures.sampleContacts) { model, ctx in
            await openPicker(model, ctx)
            select(model, count: 2)
        }
    }
}

#Preview("Onboarding, O11 picker, 100+ contacts") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, contacts: OnboardingFixtures.contacts(count: 108)) { model, ctx in
            await openPicker(model, ctx)
            select(model, count: 4)
        }
    }
}

#Preview("Onboarding, O12 picker, search with no results") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, contacts: OnboardingFixtures.contacts(count: 108)) { model, ctx in
            await openPicker(model, ctx)
            model.searchText = "zzqx"
        }
    }
}

#Preview("Onboarding, O13 picker, free cap notice") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, contacts: OnboardingFixtures.contacts(count: 30)) { model, ctx in
            await openPicker(model, ctx)
            select(model, count: ProConfig.freeContactLimit)
            if let extra = model.contacts.dropFirst(ProConfig.freeContactLimit).first {
                model.toggleSelection(for: extra.identifier)
            }
        }
    }
}

#Preview("Onboarding, O14 picker, Pro counter") {
    PreviewHost(specs: [], pro: true) { context in
        OnboardingStage(context: context, contacts: OnboardingFixtures.contacts(count: 30)) { model, ctx in
            await openPicker(model, ctx)
            select(model, count: ProConfig.freeContactLimit + 3)
        }
    }
}

#Preview("Onboarding, O15 paywall from cap notice") {
    PreviewHost(specs: []) { _ in
        PaywallView(source: "cap_onboarding")
    }
}

#Preview("Onboarding, O16 frequency step, 12 people with long name") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, contacts: Array(OnboardingFixtures.contacts(count: 12))) { model, ctx in
            await openPicker(model, ctx)
            select(model, count: 12)
            model.continueFromContactPicker()
        }
    }
}

#Preview("Onboarding, O17 last-touch step") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, contacts: Array(OnboardingFixtures.contacts(count: 12))) { model, ctx in
            await openPicker(model, ctx)
            select(model, count: 12)
            model.continueFromContactPicker()
            model.continueFromGroupAssignment()
        }
    }
}

#Preview("Onboarding, usage stats step (#570)") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: .denied, drive: openAnalytics)
    }
}

#Preview("Onboarding, O18 notifications step") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: .denied, drive: openNotifications)
    }
}

#Preview("Onboarding, O20 completing: back hidden, progress full") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: .denied) { model, ctx in
            await openNotifications(model, ctx)
            model.isCompleting = true
        }
    }
}

#Preview("Onboarding, O21 save failure toast") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: .denied) { model, ctx in
            await openNotifications(model, ctx)
            ToastCenter.shared.showError(.saveFailed("Onboarding"))
        }
    }
}

#Preview("Onboarding, O22 step layout at accessibility size") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context, status: .denied, drive: openRequired)
            .dynamicTypeSize(.accessibility3)
    }
}

#Preview("Onboarding, Bold Text, O2 welcome") {
    PreviewHost(specs: []) { context in
        OnboardingStage(context: context)
    }
    .previewBoldText()
}

// MARK: - Skipped (need a production change)
//
// O7  Picker loading: the picker is only pushed after contacts finish loading,
//     so no loading state is ever drawn; the Contacts pre-prompt just waits.
// O19 Notifications denied: onboarding completes and nothing is drawn
//     differently; requestNotificationsPermission calls UNUserNotificationCenter
//     directly, so the system alert path is not injectable.
// O23 Sample data lands on Home with demo rows: needs ContentView and its
//     post-onboarding handoff; covered by Home previews with demo data.
// O24 Without-contacts lands on Home empty state: same render as H2.
// celebratesFinish (checkmark on the finish button) needs notificationsGranted,
//     which is private(set) and only written by the system prompt result.
#endif
