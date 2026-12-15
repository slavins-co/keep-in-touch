//
//  PersonConversationContextCard.swift
//  KeepInTouch
//

import SwiftUI

struct PersonConversationContextCard: View {
    @ObservedObject var viewModel: PersonDetailViewModel

    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var draft: NextTouchNotesDraft
    @State private var nextTouchNotesText: String = ""
    @FocusState private var isNextTouchNotesFocused: Bool

    static let maxLength = 500

    init(viewModel: PersonDetailViewModel) {
        self.viewModel = viewModel
        _draft = StateObject(wrappedValue: NextTouchNotesDraft { [weak viewModel] text in
            guard let viewModel else { return }
            Self.save(text, to: viewModel)
        })
    }

    /// What the field should hold after an edit. Older notes can be longer
    /// than the limit, and no edit may cut stored text: loading it is left
    /// alone, edits up to its length pass, and typing into a full field is
    /// refused (a prefix would push the tail off). Only a paste into a field
    /// still under the limit is truncated.
    static func normalizedEdit(_ newValue: String, previous: String, stored: String?) -> String {
        let limit = max(maxLength, stored?.count ?? 0)
        guard newValue != (stored ?? ""), newValue.count > limit else {
            return newValue
        }
        return previous.count >= maxLength ? previous : String(newValue.prefix(maxLength))
    }

    /// Saves only real changes, so loading the stored text into the field
    /// does not write the person back.
    static func save(_ text: String, to viewModel: PersonDetailViewModel) {
        guard text != (viewModel.person.nextTouchNotes ?? "") else { return }
        viewModel.saveNextTouchNotes(text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text("Notes for next time")
                .font(DS.Typography.settingsHeaderTitle)
                .foregroundStyle(DS.Colors.settingsTitle)
                .accessibilityAddTraits(.isHeader)

            TextField(
                "Notes for next time",
                text: $nextTouchNotesText,
                prompt: Text("What to talk about"),
                axis: .vertical
            )
            .font(DS.Typography.notesBody)
            .lineLimit(3...6)
            .focused($isNextTouchNotesFocused)
            .padding(DS.Spacing.md)
            .frame(minHeight: DS.Spacing.tapTarget)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .onChange(of: nextTouchNotesText) { oldValue, newValue in
                let normalized = Self.normalizedEdit(
                    newValue, previous: oldValue, stored: viewModel.person.nextTouchNotes
                )
                guard normalized == newValue else {
                    nextTouchNotesText = normalized
                    return
                }
                draft.update(newValue)
            }
            .onChange(of: isNextTouchNotesFocused) { _, focused in
                if !focused { draft.flush() }
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done", action: endEditing)
                }
            }
        }
        .padding(.vertical, DS.Spacing.md)
        .onAppear {
            nextTouchNotesText = viewModel.person.nextTouchNotes ?? ""
        }
        // A swipe-down while the field is focused tears the view down without
        // a focus change, so save on the way out too (#407).
        .onDisappear {
            draft.flush()
            viewModel.notifyPersonChanged()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { draft.flush() }
        }
    }

    private func endEditing() {
        isNextTouchNotesFocused = false
    }
}
