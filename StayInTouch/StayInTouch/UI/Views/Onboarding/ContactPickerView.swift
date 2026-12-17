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
                        Button(viewModel.contactPickerContinueTitle) {
                            viewModel.continueFromContactPicker()
                        }
                        .buttonStyle(.borderedProminent)
                        .onInkProminentLabel()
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
            // P23: the step layout, "Continue" pinned, "Add people" as a
            // regular button with the text.
            OnboardingStepLayout(
                title: "No one shared yet",
                message: "You shared only some contacts. Add the people you want to keep up with."
            ) {
                OnboardingStepStamp()
            } content: {
                Button("Add people") {
                    isContactAccessPickerPresented = true
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(DS.Colors.ink)
            } secondary: {
                EmptyView()
            } primary: {
                continueButton
            }
        } else if viewModel.contacts.isEmpty {
            OnboardingStepLayout(
                title: "No one in Contacts yet",
                message: "You can add people later from Settings."
            ) {
                OnboardingStepStamp()
            } primary: {
                continueButton
            }
        } else {
            contactList
        }
    }

    /// With no one to pick, Continue moves on with nobody selected.
    private var continueButton: some View {
        OnboardingPrimaryButton(title: "Continue", action: viewModel.continueFromContactPicker)
    }

    private var contactList: some View {
        List(selection: selectionBinding) {
            OnboardingQuestionRow(Self.question)

            ForEach(groupedContacts, id: \.letter) { section in
                Section {
                    ForEach(section.contacts) { contact in
                        ContactPickerRow(
                            contact: contact,
                            isSelected: viewModel.selectedContactIds.contains(contact.identifier)
                        )
                        .onboardingListRow()
                    }
                } header: {
                    Text(section.letter)
                        .font(DS.Typography.sectionLabel)
                        .foregroundStyle(DS.Colors.secondaryText)
                        // The plain list's header inset is 16; the column is 24.
                        .padding(.leading, DS.Spacing.xxl - 16)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.Colors.paper)
        .tint(DS.Colors.ink)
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
        .motion(Motion.standard, value: viewModel.showsCapNotice, fadeWhenReduced: true)
    }

    /// Routes List selection through the view model, which enforces the free cap.
    private var selectionBinding: Binding<Set<String>> {
        Binding(
            get: { viewModel.selectedContactIds },
            set: { viewModel.updateVisibleSelection($0) }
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

/// A 24 pt stamp, 14 pt, then the name in New York. The stamp's color is
/// the one the import will store, so it matches on Home.
private struct ContactPickerRow: View {
    let contact: ContactSummary
    let isSelected: Bool

    var body: some View {
        HStack(spacing: StampSpacing.toTextInRows) {
            ContactStampView(
                cnIdentifier: contact.identifier,
                displayName: contact.displayName,
                avatarColor: AvatarColors.stableHex(for: contact.identifier),
                width: StampSize.picker.base
            )
            Text(contact.displayName)
                .font(DS.Typography.rowName)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
        .padding(.vertical, DS.Spacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// "4 of 12 free" for free users, "4 selected" for Pro. The number rolls.
private struct SelectionCountLabel: View {
    let count: Int
    let isPro: Bool

    var body: some View {
        Text(isPro ? "\(count) selected" : "\(count) of \(ProConfig.freeContactLimit) free")
            .font(DS.Typography.meta)
            .monospacedDigit()
            .lineLimit(2)
            .contentTransition(.numericText())
            .motion(Motion.quick, value: count)
    }
}

private struct CapNotice: View {
    let onSeePro: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(OnboardingViewModel.capMessage)
                .font(DS.Typography.meta)
                .foregroundStyle(DS.Colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            OnboardingSecondaryButton(title: "See Pro", action: onSeePro)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.Spacing.xxl)
        .padding(.top, DS.Spacing.md)
        // Its own ground: the notice is read, not scrolled under.
        .background(DS.Colors.paper)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(DS.Colors.separator)
                .frame(height: 0.5)
        }
    }
}

/// Presents the system contact access picker for limited Contacts access.
private struct ContactAccessPickerPresenter: ViewModifier {
    @Binding var isPresented: Bool
    let onFinish: @Sendable ([String]) -> Void

    func body(content: Content) -> some View {
        content.contactAccessPicker(isPresented: $isPresented, completionHandler: onFinish)
    }
}
