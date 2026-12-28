//
//  Mail.swift
//  "Mail day": the app's screens as real mail on the app's ink blue. Pages
//  slide out of envelopes, people are stamps, a postmark records the hello.
//

import SwiftUI

struct Headline: View {
    let text: String
    var size: CGFloat = 170
    var color: Color = .white
    var body: some View {
        Text(text)
            .font(.newYork(size))
            .lineSpacing(-size * 0.10)
            .tracking(-size * 0.012)
            .foregroundStyle(color)
            .fixedSize()
    }
}

extension View {
    /// Headline position: a shared left edge and first baseline.
    func headlinePlace(top: CGFloat = 150) -> some View {
        frame(width: Canvas.width, height: Canvas.height, alignment: .topLeading)
            .offset(x: 104, y: top)
    }
}

/// An open envelope seen from the back, with something coming out of it. The
/// mouth is at `mouth`; the pocket runs off the bottom of the frame.
struct OpenEnvelope<Page: View>: View {
    var mouth: CGFloat
    var paper: Color
    var shade: Color
    var lining: Color
    var width: CGFloat = 1240
    var flap: CGFloat = 640
    @ViewBuilder let page: Page

    var body: some View {
        let height = Canvas.height - mouth + 60
        ZStack {
            // The open flap and its printed lining, behind the page.
            Triangle().fill(paper)
                .overlay { Lining(color: lining).padding(-20).mask(Triangle().scale(x: 0.93, y: 0.9, anchor: .bottom)) }
                .frame(width: width, height: flap)
                .lying(0.6)
                .at(660, mouth - flap / 2 + 4)
            Rectangle().fill(shade).frame(width: width, height: height).at(660, mouth + height / 2)
            page
            // The pocket: side folds, then the bottom fold over them.
            ZStack(alignment: .top) {
                Pocket().fill(paper)
                    .shadow(color: .black.opacity(0.22), radius: 18, y: -6)
                Folds().stroke(shade, lineWidth: 5)
            }
            .frame(width: width, height: height)
            .at(660, mouth + height / 2)
        }
    }
}

/// The front of an open envelope's pocket: a shallow V at the mouth.
struct Pocket: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: r.origin)
            p.addLine(to: CGPoint(x: r.midX - 60, y: r.minY + 300))
            p.addQuadCurve(to: CGPoint(x: r.midX + 60, y: r.minY + 300), control: CGPoint(x: r.midX, y: r.minY + 330))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

struct Folds: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY + 860))
            p.addLine(to: CGPoint(x: r.midX - 60, y: r.minY + 318))
            p.move(to: CGPoint(x: r.maxX, y: r.minY + 860))
            p.addLine(to: CGPoint(x: r.midX + 60, y: r.minY + 318))
        }
    }
}

@MainActor let mailFrames: [(String, AnyView)] = [
    ("01-home", AnyView(ZStack {
        Tone.ink
        OpenEnvelope(mouth: 2060, paper: Color(hex: "D6E2F0"), shade: Color(hex: "B4C6DC"), lining: Tone.ink.opacity(0.55)) {
            Cut("01-home-xl", 0, 500, 1320, 1500, scale: 0.86).lying().at(660, 1500)
        }
        Stamp(initials: "SC", color: "coral", width: 330, angle: -7).at(300, 2560)
        Stamp(initials: "GA", color: "teal", width: 330, angle: 4).at(660, 2600)
        Stamp(initials: "LC", color: "sky", width: 330, angle: -3).at(1020, 2550)
        Headline(text: "See who’d\nlove to hear\nfrom you").headlinePlace()
    })),
    ("02-person", AnyView(ZStack {
        Tone.ink
        Cut("02-person-xl", 0, 420, 1320, 1200, scale: 0.90).lying().rotationEffect(.degrees(-1.5)).at(630, 1400)
        Stamp(initials: "SC", color: "coral", width: 480, angle: 6).at(1030, 960)
        PostmarkView(method: "TEXT", date: "DEC 12", size: 360).at(1000, 1190)
        Cut("02-person-xl", 20, 1650, 1300, 400).lying(1.5).rotationEffect(.degrees(1.2)).at(690, 2290)
        Headline(text: "Remember every\nconversation", size: 156).headlinePlace()
    })),
    ("03-people", AnyView(ZStack {
        Tone.ink
        Cut("03d-picker-xl", 0, 560, 1320, 2100, scale: 0.86).lying().rotationEffect(.degrees(-1)).at(600, 1920)
        Stamp(initials: "AS", color: "teal", width: 330, angle: 6).at(1100, 1520)
        Stamp(initials: "AB", color: "pink", width: 330, angle: -5).at(1060, 1920)
        Stamp(initials: "BW", color: "green", width: 330, angle: 4).at(1110, 2320)
        Stamp(initials: "CK", color: "coral", width: 330, angle: -4).at(1050, 2700)
        Headline(text: "No account.\nNo sign-in.\nNothing to sync.", size: 164).headlinePlace()
    })),
]
