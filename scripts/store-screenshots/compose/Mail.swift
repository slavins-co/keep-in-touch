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

/// A writing-size postcard: message left, stamp and postmark right.
struct Postcard: View {
    let message: String
    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Tone.stock)
            Text(message)
                .font(.newYork(92, .medium).italic())
                .lineSpacing(6)
                .foregroundStyle(Tone.ink)
                .frame(width: 640, alignment: .leading)
                .offset(x: 70, y: 84)
            VStack(spacing: 84) {
                ForEach(0..<3, id: \.self) { _ in Rectangle().fill(Tone.ink.opacity(0.28)).frame(height: 4) }
            }
            .frame(width: 380)
            .offset(x: 750, y: 510)
        }
        .frame(width: 1200, height: 780)
        .lying(1.2)
    }
}

/// An address book, open at the page a real screen is printed on, with the
/// letter tabs down its edge.
struct AddressBook<Page: View>: View {
    let tabs: [(String, String)] = [("A", "coral"), ("B", "amber"), ("C", "green"), ("D", "teal"), ("E", "sky"), ("F", "lilac"), ("G", "pink")]
    @ViewBuilder let page: Page

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Cover, then the edges of the pages under this one.
            UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 60).fill(Tone.initials("coral")).frame(width: 1206, height: 2300).lying(1.2)
            ForEach(0..<tabs.count, id: \.self) { i in
                UnevenRoundedRectangle(bottomTrailingRadius: 30, topTrailingRadius: 30)
                    .fill(Tone.field(tabs[i].1))
                    .overlay {
                        Text(tabs[i].0)
                            .font(.system(size: 104, weight: .bold).width(.compressed))
                            .foregroundStyle(Tone.initials(tabs[i].1))
                            .offset(x: 14)
                    }
                    .frame(width: 170, height: 236)
                    .shadow(color: .black.opacity(0.18), radius: 8, x: 4, y: 3)
                    .offset(x: 1100, y: 110 + CGFloat(i) * 250)
            }
            Rectangle().fill(Color(hex: "DDE1E8")).frame(width: 1130, height: 2300).offset(x: 14, y: 58)
            page
                .frame(width: 1118, height: 2300, alignment: .topLeading)
                .background(Tone.paper)
                .clipped()
                .shadow(color: .black.opacity(0.16), radius: 8, x: 3)
                .offset(y: 46)
        }
        .frame(width: 1240, height: 2300, alignment: .topLeading)
    }
}

/// A front door's letter plate, with something arriving through it.
struct LetterPlate<Mail: View>: View {
    @ViewBuilder let mail: Mail
    private let brass = LinearGradient(colors: [Color(hex: "E9DEBE"), Color(hex: "B79F66"), Color(hex: "D9C894")], startPoint: .top, endPoint: .bottom)

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 46).fill(brass).frame(width: 1190, height: 430)
                .shadow(color: .black.opacity(0.45), radius: 26, y: 16)
            RoundedRectangle(cornerRadius: 16).fill(Color(hex: "0A1424")).frame(width: 1030, height: 210)
            ForEach([-552.0, 552.0], id: \.self) { x in
                Circle().fill(Color(hex: "8F7A45")).frame(width: 34, height: 34).offset(x: x)
            }
            mail
        }
    }
}

/// A block of stamps, not yet torn apart: the sample people, in their colors.
struct StampBlock: View {
    private let people = [("SC", "coral"), ("GA", "teal"), ("LC", "sky"), ("ER", "rose"), ("MN", "lilac"),
                          ("JN", "pink"), ("AB", "amber"), ("LR", "green"), ("EL", "coral"), ("NP", "teal")]
    private let width: CGFloat = 226
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<5, id: \.self) { column in
                        let person = people[row * 5 + column]
                        Stamp(initials: person.0, color: person.1, width: width)
                    }
                }
            }
        }
        .rotationEffect(.degrees(-2))
    }
}

/// The app's cancelled stamp at poster size.
struct Cancelled: View {
    let initials: String, color: String, method: String, date: String
    let width: CGFloat
    var angle: Double = 5
    var ink: Color = Tone.ink
    var body: some View {
        ZStack {
            Stamp(initials: initials, color: color, width: width, angle: angle)
            PostmarkView(method: method, date: date, size: width * 0.85, color: ink)
                .offset(x: -width * 0.05, y: width * 0.45)
        }
    }
}

@MainActor private func onField(_ color: String, _ text: String, size: CGFloat = 160) -> some View {
    Headline(text: text, size: size, color: Tone.initials(color)).headlinePlace()
}

@MainActor let mailFrames: [(String, AnyView)] = [
    ("01-home", AnyView(ZStack {
        Tone.ink
        OpenEnvelope(mouth: 2080, paper: Color(hex: "D6E2F0"), shade: Color(hex: "B4C6DC"), lining: Tone.ink.opacity(0.55)) {
            Cut("01-home", 0, 480, 1320, 1900, scale: 0.88).lying().at(660, 1700)
        }
        Stamp(initials: "SC", color: "coral", width: 400, angle: 6).at(1000, 2560)
        Headline(text: "See who’d\nlove to hear\nfrom you", size: 184).headlinePlace()
    })),
    ("02-person", AnyView(ZStack {
        Tone.field("coral")
        Postcard(message: "Sarah, how’s\nthe new job?\nDid you find\na place?")
            .rotationEffect(.degrees(-3)).at(660, 2290)
        Cancelled(initials: "SC", color: "coral", method: "TEXT", date: Day.ago(0), width: 330).at(1010, 2110)
        Cut("02-person", 0, 1610, 1320, 910, scale: 0.90).lying(1.1).rotationEffect(.degrees(1)).at(660, 1370)
        onField("coral", "Pick up\nright where\nyou left off", size: 184)
    })),
    ("03-people", AnyView(ZStack {
        Tone.ink
        AddressBook {
            Cut("03-picker", 0, 560, 1320, 2010, scale: 0.90).offset(x: -20)
        }
        .at(660, 2020)
        Headline(text: "No account.\nNo sign-in.\nNothing to sync.", size: 164).headlinePlace()
    })),
    ("04-log", AnyView(ZStack {
        Tone.field("teal")
        Cancelled(initials: "SC", color: "coral", method: "CALL", date: Day.ago(0), width: 760).at(720, 2170)
        Cut("04-log", 0, 200, 1320, 900, scale: 0.92).clipShape(.rect(cornerRadius: 60)).lying(1.1).at(660, 1080)
        onField("teal", "Log a hello\nin two taps", size: 184)
    })),
    ("05-reminder", AnyView(ZStack {
        Tone.ink
        LetterPlate { EmptyView() }.at(660, 1240)
        Cut("05-reminder", 0, 150, 1320, 330).at(660, 1500)
        Headline(text: "A nudge when\nit’s time", size: 184).headlinePlace()
    })),
    ("06-widget", AnyView(ZStack {
        Tone.field("amber")
        Phone(name: "06-widget", width: 1040).at(660, 2110)
        Cut("06-widget", 91, 283, 1138, 531, scale: 1.09).clipShape(.rect(cornerRadius: 78, style: .continuous)).lying(1.5).at(660, 1450)
        onField("amber", "Your circle,\nright on your\nhome screen", size: 176)
    })),
    ("07-stats", AnyView(ZStack {
        Tone.ink
        StampBlock().at(660, 1190)
        Cut("07-stats", 28, 764, 1264, 1330, scale: 0.94).lying(1.3).at(660, 2020)
        Text("Stats are part of Pro")
            .font(.newYork(58, .medium)).foregroundStyle(.white.opacity(0.85)).at(660, 2745)
        Headline(text: "See how you’re\ndoing across all\nyour friends", size: 160).headlinePlace()
    })),
    ("08-shortcuts", AnyView(ZStack {
        Tone.field("lilac")
        Cancelled(initials: "AB", color: "amber", method: "TEXT", date: Day.ago(0), width: 760).at(720, 2150)
        Cut("08-shortcuts", 26, 190, 1268, 432, scale: 0.94).clipShape(.rect(cornerRadius: 118, style: .continuous)).lying(1.1).at(660, 960)
        onField("lilac", "Log a hello from\nShortcuts, too", size: 160)
    })),
]
