//
//  LongNoteEditTests.swift
//  KeepInTouchTests
//
//  #580: a note from a shortcut or a file can be over the 500-character
//  limit, and fixing a typo in it must not cut the rest.
//

import Combine
import SwiftUI
import UIKit
import XCTest
@testable import StayInTouch

@MainActor
final class LongNoteEditTests: XCTestCase {
    private final class Note: ObservableObject { @Published var text = "" }

    private struct Host: View {
        @ObservedObject var note: Note
        var body: some View {
            Form { TouchTimeAndNotesFields(selectedTimeOfDay: .constant(nil), notes: $note.text) { EmptyView() } }
        }
    }

    /// Opens the shared notes field on `start`, then applies `edit`.
    private func edited(_ start: String, _ edit: (String) -> String) async throws -> String {
        let note = Note()
        note.text = start
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        window.rootViewController = UIHostingController(rootView: Host(note: note))
        window.isHidden = false
        window.layoutIfNeeded()
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(200))
        note.text = edit(note.text)
        try await Task.sleep(for: .milliseconds(300))
        return note.text
    }

    private let long = String(repeating: "a", count: 799) + "z"

    func testFixingATypo_keepsTheWholeNote() async throws {
        let result = try await edited(long) { "b" + $0.dropFirst() }
        XCTAssertEqual(result, "b" + long.dropFirst())
    }

    func testALongNote_doesNotGrow() async throws {
        let appended = try await edited(long) { $0 + "more" }
        XCTAssertEqual(appended, long)
        let inserted = try await edited(long) { "more" + $0 }
        XCTAssertEqual(inserted, long)
    }

    func testANewNote_stillStopsAtTheLimit() async throws {
        let result = try await edited("") { _ in String(repeating: "a", count: 600) }
        XCTAssertEqual(result.count, TouchNotes.characterLimit)
    }

    func testReplacingAnOrdinaryNote_keepsTheStartOfALongPaste() async throws {
        let result = try await edited("Coffee") { _ in String(repeating: "b", count: 600) }
        XCTAssertEqual(result, String(repeating: "b", count: TouchNotes.characterLimit))
    }
}
