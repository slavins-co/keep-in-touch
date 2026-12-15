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
        .padding(.vertical, DS.Spacing.md)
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

    private func endEditing() {
        isNextTouchNotesFocused = false
    }
}
