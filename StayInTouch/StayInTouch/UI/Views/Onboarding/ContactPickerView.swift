//
//  ContactPickerView.swift
//  KeepInTouch
//
//  Created by Codex on 2/2/26.
//

import ContactsUI
import SwiftUI

/// Onboarding contact picker: a native multi-select `List` with search, a
/// running count in the bottom toolbar, and the free cap explained inline
/// when a free user tries to pick one person too many. With iOS 18+ limited
/// Contacts access it offers the system contact access picker.
struct ContactPickerView: View {
    @ObservedObject var viewModel: OnboardingViewModel
    @EnvironmentObject private var purchaseManager: PurchaseManager

    @State private var paywallTrigger: PaywallTrigger?
    @State private var isContactAccessPickerPresented = false

    private static let question = "Who do you want to keep in touch with?"

    var body: some View {
        content
            .navigationTitle(Self.question)
            .toolbar {
                if viewModel.isLimitedAccess && !viewModel.contacts.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Add more people", systemImage: "person.crop.circle.badge.plus") {
                            isContactAccessPickerPresented = true
                        }
                    }
                }
                if !viewModel.contacts.isEmpty {
                    ToolbarItemGroup(placement: .bottomBar) {
                        SelectionCountLabel(
                            count: viewModel.selectedContactIds.count,
                            isPro: purchaseManager.isPro
                        )
                        Spacer()
                        Button("Continue") {
                            viewModel.continueFromContactPicker()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.selectedContactIds.isEmpty)
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: viewModel.selectedContactIds)
            .modifier(ContactAccessPickerPresenter(isPresented: $isContactAccessPickerPresented) { ids in
                Task { await viewModel.contactAccessPickerDidFinish(newlySharedIds: ids) }
            })
            .sheet(item: $paywallTrigger) { trigger in
                PaywallView(source: trigger.source)
                    .environmentObject(purchaseManager)
            }
            .onAppear { viewModel.isPro = purchaseManager.isPro }
            .onChange(of: purchaseManager.isPro) { _, isPro in
                viewModel.isPro = isPro
            }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.showsLimitedEmptyState {
            ContentUnavailableView {
                Label("No one shared yet", systemImage: Symbols.people)
            } description: {
                Text("You chose to share only some contacts. Add the people you want to keep in touch with.")
            } actions: {
                Button("Add People") {
                    isContactAccessPickerPresented = true
                }
                .buttonStyle(.borderedProminent)
                skipButton
            }
        } else if viewModel.contacts.isEmpty {
            ContentUnavailableView {
                Label("No contacts yet", systemImage: Symbols.people)
            } description: {
                Text("There is no one in Contacts yet. You can add people later.")
            } actions: {
                skipButton
            }
        } else {
            contactList
        }
    }

    private var skipButton: some View {
        Button("Skip for Now") {
            viewModel.continueFromContactPicker()
        }
        .buttonStyle(.borderless)
    }

    private var contactList: some View {
        List(selection: selectionBinding) {
            Section {
            } header: {
                Text(Self.question)
                    .font(DS.Typography.title)
                    .foregroundStyle(.primary)
                    .textCase(nil)
                    .accessibilityAddTraits(.isHeader)
            }

            ForEach(groupedContacts, id: \.letter) { section in
                Section(section.letter) {
                    ForEach(section.contacts) { contact in
                        ContactPickerRow(
                            name: contact.displayName,
                            isSelected: viewModel.selectedContactIds.contains(contact.identifier)
                        )
                    }
                }
            }
        }
        .environment(\.editMode, .constant(.active))
        .searchable(
            text: searchBinding,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search"
        )
        .overlay {
            if !viewModel.searchText.isEmpty && viewModel.filteredContacts.isEmpty {
                ContentUnavailableView.search(text: viewModel.searchText)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if viewModel.showsCapNotice {
                CapNotice {
                    paywallTrigger = PaywallTrigger(source: "cap_onboarding")
                }
                .transition(.opacity)
            }
        }
        .motion(value: viewModel.showsCapNotice)
    }

    /// Routes List selection through the view model, which enforces the free cap.
    private var selectionBinding: Binding<Set<String>> {
        Binding(
            get: { viewModel.selectedContactIds },
            set: { viewModel.updateSelection($0) }
        )
    }

    private var searchBinding: Binding<String> {
        Binding(
            get: { viewModel.searchText },
            set: { viewModel.searchText = String($0.prefix(100)) }
        )
    }

    private var groupedContacts: [(letter: String, contacts: [ContactSummary])] {
        let grouped = Dictionary(grouping: viewModel.filteredContacts) { contact -> String in
            let firstChar = contact.displayName.prefix(1).uppercased()
            return firstChar.rangeOfCharacter(from: CharacterSet.letters) != nil ? firstChar : "#"
        }

        return grouped.sorted { lhs, rhs in
            if lhs.key == "#" { return false }
            if rhs.key == "#" { return true }
            return lhs.key < rhs.key
        }.map { key, contacts in
            (letter: key, contacts: contacts.sorted { $0.displayName < $1.displayName })
        }
    }
}

private struct ContactPickerRow: View {
    let name: String
    let isSelected: Bool

    var body: some View {
        Text(name)
            .font(DS.Typography.contactName)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// "4 of 12 free" for free users, "4 selected" for Pro. The number rolls.
private struct SelectionCountLabel: View {
    let count: Int
    let isPro: Bool

    var body: some View {
        Text(isPro ? "\(count) selected" : "\(count) of \(ProConfig.freeContactLimit) free")
            .font(.subheadline)
            .monospacedDigit()
            .lineLimit(2)
            .contentTransition(.numericText())
            .motion(value: count)
    }
}

private struct CapNotice: View {
    let onSeePro: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text("The free version keeps up to \(ProConfig.freeContactLimit) people. Unlock Pro for more.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("See Pro", action: onSeePro)
                .buttonStyle(.bordered)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.md)
        .background(.bar)
    }
}

/// Presents the iOS 18 contact access picker; a no-op on iOS 17, where
/// limited Contacts access does not exist.
private struct ContactAccessPickerPresenter: ViewModifier {
    @Binding var isPresented: Bool
    let onFinish: @Sendable ([String]) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.contactAccessPicker(isPresented: $isPresented, completionHandler: onFinish)
        } else {
            content
        }
    }
}
