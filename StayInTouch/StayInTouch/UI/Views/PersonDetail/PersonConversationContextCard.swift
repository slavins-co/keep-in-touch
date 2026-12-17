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
    @State private var loadedNotes: String = ""
    @FocusState private var isNextTouchNotesFocused: Bool

    static let maxLength = 500

    init(viewModel: PersonDetailViewModel) {
        self.viewModel = viewModel
        _draft = StateObject(wrappedValue: NextTouchNotesDraft { [weak viewModel] text in
            guard let viewModel else { return }
            Self.save(text, to: viewModel)
        })
    }

    /// What the field should hold after an edit. `loaded` is the text the
    /// field opened with: it must stay fixed while editing, because autosave
    /// shrinks the stored note as the user deletes. Older notes can be longer
    /// than the limit, and no edit may cut their text, so over the limit only
    /// the end of what was just appended is trimmed; anything else is refused
    /// (a prefix would push the tail off).
    static func normalizedEdit(_ newValue: String, previous: String, loaded: String) -> String {
        let limit = max(maxLength, loaded.count)
        guard newValue != loaded, newValue.count > limit else { return newValue }
        return newValue.hasPrefix(previous) ? String(newValue.prefix(limit)) : previous
    }

    /// Saves only real changes, so loading the stored text into the field
    /// does not write the person back.
    static func save(_ text: String, to viewModel: PersonDetailViewModel) {
        guard text != (viewModel.person.nextTouchNotes ?? "") else { return }
        viewModel.saveNextTouchNotes(text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("For next time")
                .font(DS.Typography.sectionLabel)
                .foregroundStyle(DS.Colors.secondaryText)
                .accessibilityAddTraits(.isHeader)

            // Top-aligned: an empty vertical field reports its baseline
            // under the placeholder, so firstTextBaseline drops the mark.
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                Text("P.S.")
                    .font(DS.Typography.psMark)
                    .foregroundStyle(DS.Colors.ink)
                    .accessibilityHidden(true)
                notesField
            }
        }
        .padding(.vertical, DS.Spacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Hairline() }
        .overlay(alignment: .bottom) { Hairline() }
        .onAppear {
            loadedNotes = viewModel.person.nextTouchNotes ?? ""
            nextTouchNotesText = loadedNotes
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

    /// The same inline field as before (3-6 lines, scrolls inside, draft
    /// autosave), restyled: New York italic on paper, no fill (P19).
    private var notesField: some View {
        TextField(
            "For next time",
            text: $nextTouchNotesText,
            prompt: Text("What to talk about next time").foregroundStyle(DS.Colors.secondaryText),
            axis: .vertical
        )
        .font(DS.Typography.psNote)
        .foregroundStyle(DS.Colors.primaryText)
        .lineLimit(3...6)
        .frame(minHeight: DS.Spacing.tapTarget, alignment: .topLeading)
        .focused($isNextTouchNotesFocused)
        .onChange(of: nextTouchNotesText) { oldValue, newValue in
            let normalized = Self.normalizedEdit(newValue, previous: oldValue, loaded: loadedNotes)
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

    private func endEditing() {
        isNextTouchNotesFocused = false
    }
}
