//
//  OnboardingChoiceList.swift
//  KeepInTouch
//
//  Shared list for the frequency and last-connected onboarding steps (issue
//  #401 O3): the question as a header, a "Set all" row, then one row per
//  person with a trailing menu picker. Values are pre-filled, so Continue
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
            Section {
                SetAllRow(
                    options: options,
                    title: title,
                    sharedValue: sharedValue,
                    applyToAll: applyToAll
                )
            } header: {
                Text(question)
                    .font(DS.Typography.title)
                    .foregroundStyle(.primary)
                    .textCase(nil)
                    .accessibilityAddTraits(.isHeader)
            }

            Section {
                ForEach(people) { person in
                    PersonChoiceRow(
                        name: person.displayName,
                        options: options,
                        title: title,
                        selection: selection(person)
                    )
                }
            } footer: {
                Text("You can change this anytime on their page.")
            }
        }
        .navigationTitle(question)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Spacer()
                Button("Continue", action: onContinue)
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(DS.Colors.onInk)
                    .disabled(isContinueDisabled)
            }
        }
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
        } else {
            HStack {
                label
                Spacer(minLength: DS.Spacing.md)
                control
            }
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
                .font(DS.Typography.contactName)
                .accessibilityHidden(true)
        } control: {
            Picker(name, selection: $selection) {
                ForEach(options, id: \.self) { option in
                    Text(title(option)).tag(option)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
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
                .font(DS.Typography.contactName)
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
            }
            .accessibilityLabel("Set all")
            .accessibilityValue(valueText)
        }
    }
}
