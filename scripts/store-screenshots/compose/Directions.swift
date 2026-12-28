//
//  Directions.swift
//  The two looks not chosen, as three-frame samples: "special issue" (every
//  frame is one poster-size stamp) and "the letter" (one friendship, told as
//  the lines of a letter).
//

import SwiftUI

// MARK: - Special issue

/// The whole frame as one stamp: ink backing in the holes, one flat field, one
/// huge denomination, a caption, and a real piece of the app.
struct IssueFrame<Art: View>: View {
    let color: String
    let mark: String
    var markSize: CGFloat = 1250
    var markY: CGFloat = 1190
    let caption: String
    @ViewBuilder let art: Art

    var body: some View {
        let dark = Tone.initials(color)
        ZStack {
            Tone.ink
            PerforatedEdge(notchRadius: 34, pitch: 110).fill(Tone.stock).padding(24)
            Tone.field(color).padding(100)
            Text(mark)
                .font(.system(size: markSize, weight: .bold).width(.compressed))
                .foregroundStyle(dark)
                .fixedSize()
                .at(660, markY)
            Text(caption)
                .font(.newYork(142))
                .lineSpacing(-14)
                .foregroundStyle(dark)
                .frame(width: 1040, alignment: .leading)
                .at(680, 370)
            art
            HStack {
                Text("Keep In Touch")
                Spacer()
                Text("First class")
            }
            .font(.system(size: 62, weight: .bold).width(.compressed))
            .foregroundStyle(dark)
            .frame(width: 1040)
            .at(660, 2690)
        }
    }
}

@MainActor let issueFrames: [(String, AnyView)] = [
    ("01-home", AnyView(IssueFrame(color: "coral", mark: "Hi", markSize: 1300, markY: 1230, caption: "See who’d love\nto hear from you") {
        Cut("01-home-xl", 0, 1070, 1320, 760, scale: 0.80)
            .clipShape(.rect(cornerRadius: 26)).lying(0.6).at(660, 2210)
    })),
    ("02-person", AnyView(IssueFrame(color: "teal", mark: "P.S.", markSize: 930, markY: 1220, caption: "Remember every\nconversation") {
        Cut("02-person-xl", 0, 1650, 1320, 390, scale: 0.80)
            .clipShape(.rect(cornerRadius: 26)).lying(0.6).at(660, 2010)
        PostmarkView(method: "TEXT", date: "DEC 12", size: 420, color: Tone.initials("teal")).at(850, 2420)
    })),
    ("03-people", AnyView(IssueFrame(color: "sky", mark: "0", markSize: 1350, markY: 1330, caption: "No account.\nNo sign-in.\nNothing to sync.") {
        Cut("03d-picker-xl", 0, 1100, 1320, 700, scale: 0.80)
            .clipShape(.rect(cornerRadius: 26)).lying(0.6).at(660, 2270)
    })),
]

// MARK: - The letter

/// Letter paper, very large type, one real piece of the app as the enclosure.
struct LetterFrame<Art: View>: View {
    let line: String
    var size: CGFloat = 268
    let note: String
    @ViewBuilder let art: Art

    var body: some View {
        ZStack {
            Color(hex: "F3F5F8")
            Text(line)
                .font(.newYork(size, .semibold))
                .lineSpacing(-size * 0.09)
                .tracking(-size * 0.015)
                .foregroundStyle(Tone.ink)
                .frame(width: 1140, height: 1500, alignment: .topLeading)
                .at(676, 1080)
            Text(note)
                .font(.newYork(74, .medium).italic())
                .foregroundStyle(Tone.quiet)
                .frame(width: 1120, alignment: .leading)
                .at(666, 1590)
            art
        }
    }
}

@MainActor let letterFrames: [(String, AnyView)] = [
    ("01-home", AnyView(LetterFrame(line: "Sarah,\nhow’s the\nnew job?", note: "Know who to write to, and what to ask.") {
        Stamp(initials: "SC", color: "coral", width: 330, angle: 4).at(1100, 290)
        Cut("01-home-xl", 0, 1070, 1320, 1160).lying(0.7).at(660, 2330)
    })),
    ("02-person", AnyView(LetterFrame(line: "P.S. Did\nyou find\na place?", note: "Every note is there the next time you talk.") {
        Cut("02-person-xl", 0, 1650, 1320, 900).lying(0.7).at(660, 2230)
    })),
    ("03-people", AnyView(LetterFrame(line: "This stays\nbetween\nus.", note: "No account. No sign-in. Nothing to sync.") {
        Cut("03d-picker-xl", 0, 540, 1320, 1180).lying(0.7).at(660, 2340)
    })),
]
