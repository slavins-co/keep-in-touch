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

    private static let maxLength = 500

    init(viewModel: PersonDetailViewModel) {
        self.viewModel = viewModel
        _draft = StateObject(wrappedValue: NextTouchNotesDraft { [weak viewModel] text in
            guard let viewModel else { return }
            Self.save(text, to: viewModel)
        })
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
            .onChange(of: nextTouchNotesText) { _, newValue in
                guard newValue.count <= Self.maxLength else {
                    nextTouchNotesText = String(newValue.prefix(Self.maxLength))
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
        .onDisappear(perform: draft.flush)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { draft.flush() }
        }
    }

    private func endEditing() {
        isNextTouchNotesFocused = false
    }
}
