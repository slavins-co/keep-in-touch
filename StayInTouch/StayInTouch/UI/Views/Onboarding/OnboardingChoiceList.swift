//
//  OnboardingChoiceList.swift
//  KeepInTouch
//
//  Shared list for the frequency and last-connected onboarding steps (issue
//  #401 O3; restyled in P23, #465): the question as a header row, a "Set all"
//  row, then one plain row per person on paper with a trailing menu in ink. Values are pre-filled, so Continue
//  works at once. At accessibility text sizes each row stacks the name above
//  its menu so neither truncates.
//

import SwiftUI

struct OnboardingChoiceList<Value: Hashable>: View {
    let question: String
    let people: [ContactSummary]
    let options: [Value]
    let title: (Value) -> String
    let selection: (ContactSummary) -> Binding<Value>
    /// The value everyone shares, or nil when people differ.
    let sharedValue: Value?
    let applyToAll: (Value) -> Void
    var isContinueDisabled = false
    let onContinue: () -> Void

    var body: some View {
        List {
            OnboardingQuestionRow(question)

            SetAllRow(
                options: options,
                title: title,
                sharedValue: sharedValue,
                applyToAll: applyToAll
            )
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            .onboardingListRow(bottom: DS.Spacing.lg)

            peopleRows

            Text("You can change this anytime on their page.")
                .font(DS.Typography.meta)
                .foregroundStyle(DS.Colors.secondaryText)
                .listRowSeparator(.hidden)
                .onboardingListRow(top: DS.Spacing.md)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.Colors.paper)
        .tint(DS.Colors.ink)
        .navigationTitle(question)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Spacer()
                Button("Continue", action: onContinue)
                    .buttonStyle(.borderedProminent)
                    .onInkProminentLabel()
                    .disabled(isContinueDisabled)
            }
        }
    }
}

extension OnboardingChoiceList {
    /// One plain row per person, hairlines from the name.
    private var peopleRows: some View {
        ForEach(people) { person in
            PersonChoiceRow(
                name: person.displayName,
                options: options,
                title: title,
                selection: selection(person)
            )
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            .onboardingListRow()
        }
    }
}

/// The question at the top of a choice or picker step: New York largeTitle
/// in `text`, a header row on paper with no hairline (P23).
struct OnboardingQuestionRow: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(DS.Typography.onboardingTitle)
            .foregroundStyle(DS.Colors.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, DS.Spacing.sm)
            .padding(.bottom, DS.Spacing.md)
            .listRowSeparator(.hidden)
            .selectionDisabled()
            .onboardingListRow()
    }
}

extension View {
    /// A plain row on paper at the 24 pt margins. A row whose hairline should
    /// start somewhere other than its leading edge sets its own
    /// `listRowSeparatorLeading` guide on that view.
    func onboardingListRow(top: CGFloat = 0, bottom: CGFloat = 0) -> some View {
        self
            .listRowBackground(DS.Colors.paper)
            .listRowInsets(EdgeInsets(top: top, leading: DS.Spacing.xxl, bottom: bottom, trailing: DS.Spacing.xxl))
    }
}

/// Name leading, value trailing; stacked at accessibility text sizes.
private struct AdaptiveChoiceRow<Name: View, Control: View>: View {
    @ViewBuilder let label: Name
    @ViewBuilder let control: Control

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                label
                control
            }
            .padding(.vertical, DS.Spacing.sm)
        } else {
            HStack(alignment: .firstTextBaseline) {
                label
                Spacer(minLength: DS.Spacing.sm)
                control
            }
            .padding(.vertical, 10)
        }
    }
}

/// One person: VoiceOver reads the picker as the person's name plus the value.
private struct PersonChoiceRow<Value: Hashable>: View {
    let name: String
    let options: [Value]
    let title: (Value) -> String
    @Binding var selection: Value

    var body: some View {
        AdaptiveChoiceRow {
            Text(name)
                .font(DS.Typography.rowName)
                .accessibilityHidden(true)
        } control: {
            Picker(name, selection: $selection) {
                ForEach(options, id: \.self) { option in
                    Text(title(option)).tag(option)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .tint(DS.Colors.ink)
        }
    }
}

/// "Set all": a menu that applies one value to everyone. Shows the shared
/// value, or "Mixed" once people differ.
private struct SetAllRow<Value: Hashable>: View {
    let options: [Value]
    let title: (Value) -> String
    let sharedValue: Value?
    let applyToAll: (Value) -> Void

    private var valueText: String {
        sharedValue.map(title) ?? "Mixed"
    }

    var body: some View {
        AdaptiveChoiceRow {
            Text("Set all")
                .font(DS.Typography.sectionLabel)
                .accessibilityHidden(true)
        } control: {
            Menu {
                ForEach(options, id: \.self) { option in
                    Button(title(option)) { applyToAll(option) }
                }
            } label: {
                HStack(spacing: DS.Spacing.xs) {
                    Text(valueText)
                    Image(systemName: "chevron.up.chevron.down")
                        .imageScale(.small)
                }
                .font(DS.Typography.body)
                .foregroundStyle(DS.Colors.ink)
            }
            .accessibilityLabel("Set all")
            .accessibilityValue(valueText)
        }
    }
}
