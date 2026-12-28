//
//  Mail.swift
//  "Mail day": the app's screens as real mail on the app's ink blue. Pages
//  slide out of envelopes, people are stamps, a postmark records the hello.
//  Every screen, widget and reminder is cut from a real capture; the paper,
//  the mailbox and the picture of the last 90 days are drawn.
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

/// A roadside mailbox seen from the front, open, with the flag up.
struct Mailbox<Mail: View>: View {
    @ViewBuilder let mail: Mail
    private let steel = Color(hex: "BEDBE9"), shade = Color(hex: "8FB3C9"), dark = Color(hex: "0C182B")

    private func arch(_ width: CGFloat, _ height: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: width / 2, bottomLeadingRadius: 26, bottomTrailingRadius: 26, topTrailingRadius: width / 2)
    }

    private func letter(_ color: String, _ initials: String, _ x: CGFloat, _ y: CGFloat, _ angle: Double) -> some View {
        ZStack(alignment: .topTrailing) {
            Rectangle().fill(Tone.stock)
            Triangle(down: true).stroke(Tone.ink.opacity(0.18), lineWidth: 4).frame(height: 230)
            Stamp(initials: initials, color: color, width: 104).padding(20)
        }
        .frame(width: 560, height: 420)
        .lying(0.5)
        .rotationEffect(.degrees(angle))
        .at(x, y)
    }

    var body: some View {
        ZStack {
            Ellipse().fill(Tone.deepInk).frame(width: 2100, height: 720).at(660, 2900)
            // The post, then the flag on its arm.
            Rectangle().fill(LinearGradient(colors: [Color(hex: "C9A27A"), Color(hex: "9C7750")], startPoint: .leading, endPoint: .trailing))
                .frame(width: 210, height: 640).at(660, 2560)
            UnevenRoundedRectangle(bottomTrailingRadius: 14, topTrailingRadius: 14).fill(Color(hex: "D9705C"))
                .frame(width: 190, height: 130).at(1215, 905)
            RoundedRectangle(cornerRadius: 10).fill(Color(hex: "B95442")).frame(width: 34, height: 560).at(1118, 1120)
            Circle().fill(shade).frame(width: 62, height: 62).at(1118, 1370)
            // The box: shell, rim, inside.
            arch(960, 1290).fill(steel).frame(width: 960, height: 1290).lying(1.2).at(640, 1455)
            arch(860, 1200).fill(shade).frame(width: 860, height: 1200).at(640, 1470)
            arch(820, 1170).fill(dark).frame(width: 820, height: 1170).at(640, 1475)
            ZStack {
                letter("teal", "GA", 560, 1330, -9)
                letter("amber", "AB", 760, 1420, 7)
                letter("sky", "LC", 610, 1560, -4)
            }
            .mask(arch(820, 1170).frame(width: 820, height: 1170).at(640, 1475))
            // The door, folded down toward you.
            UnevenRoundedRectangle(bottomLeadingRadius: 300, bottomTrailingRadius: 300).fill(steel)
                .overlay { UnevenRoundedRectangle(bottomLeadingRadius: 270, bottomTrailingRadius: 270).stroke(shade, lineWidth: 7).padding(30) }
                .frame(width: 980, height: 330).lying(0.9).at(640, 2245)
            RoundedRectangle(cornerRadius: 12).fill(shade).frame(width: 960, height: 26).at(640, 2086)
            mail
        }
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

/// How the sample people were reached over 90 days, as the app's own Stats
/// screen reports it (07-mix.png). Drawn pictures of it must match: if the
/// sample data changes, read the new numbers off that capture.
struct Mix: Identifiable {
    let method: String, symbol: String, color: String, percent: Int, count: Int
    var id: String { method }
    /// The counts add up to the total under the list, 130.
    static let all = [
        Mix(method: "Text", symbol: "message", color: "sky", percent: 35, count: 45),
        Mix(method: "Call", symbol: "phone", color: "coral", percent: 30, count: 39),
        Mix(method: "In person", symbol: "person.2", color: "amber", percent: 18, count: 23),
        Mix(method: "FaceTime", symbol: "video", color: "teal", percent: 15, count: 20),
        Mix(method: "Email", symbol: "envelope", color: "lilac", percent: 2, count: 3),
    ]
}

/// One small stamp for every hello, sorted by how it was said.
struct HelloSheet: View {
    var body: some View {
        let hellos = Mix.all.flatMap { mix in Array(repeating: mix, count: mix.count) }
        VStack(spacing: 6) {
            ForEach(0..<10, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(0..<13, id: \.self) { column in
                        let index = row * 13 + column
                        if index < hellos.count {
                            ZStack {
                                PerforatedEdge(notchRadius: 5.5, pitch: 14.4).fill(Tone.stock)
                                Image(systemName: hellos[index].symbol)
                                    .font(.system(size: 36, weight: .semibold))
                                    .foregroundStyle(Tone.initials(hellos[index].color))
                                    .frame(width: 68, height: 82)
                                    .background(Tone.field(hellos[index].color))
                            }
                            .frame(width: 86, height: 100)
                        } else {
                            Color.clear.frame(width: 86, height: 100)
                        }
                    }
                }
            }
        }
    }
}

/// The app's own breakdown, which the drawing above it pictures.
struct MixCard: View {
    var body: some View {
        Cut("07-mix", 28, 1516, 1264, 1096, scale: 0.80)
            .clipShape(.rect(cornerRadius: 40, style: .continuous)).lying(1.2)
    }
}

/// Mail in five piles, as high as the share of hellos each stands for.
struct MailPiles: View {
    var body: some View {
        HStack(alignment: .bottom, spacing: 22) {
            ForEach(Mix.all) { mix in
                VStack(spacing: 20) {
                    VStack(spacing: 3) {
                        ForEach(0..<max(1, Int((Double(mix.percent) / 1.5).rounded())), id: \.self) { i in
                            RoundedRectangle(cornerRadius: 5)
                                .fill(i.isMultiple(of: 3) ? Tone.stock : Tone.field(mix.color))
                                .frame(width: 206, height: 27)
                                .shadow(color: .black.opacity(0.25), radius: 2, y: 2)
                                .offset(x: CGFloat([0, 7, -5, 3, -8, 5, -2][i % 7]))
                        }
                    }
                    Text(mix.method).font(.system(size: 44, weight: .semibold)).foregroundStyle(Tone.field(mix.color)).fixedSize()
                }
                .frame(width: 222)
            }
        }
    }
}

struct Subline: View {
    let text: String
    var color: Color = .white.opacity(0.86)
    var size: CGFloat = 62
    var body: some View { Text(text).font(.newYork(size, .medium)).foregroundStyle(color).fixedSize() }
}

@MainActor private func onField(_ color: String, _ text: String, size: CGFloat = 160) -> some View {
    Headline(text: text, size: size, color: Tone.initials(color)).headlinePlace()
}

/// One real widget with a name under it.
struct NamedWidget: View {
    let cut: Cut
    let radius: CGFloat
    let name: String
    var body: some View {
        VStack(spacing: 22) {
            cut.clipShape(.rect(cornerRadius: radius, style: .continuous)).lying(0.8)
            Text(name).font(.system(size: 46, weight: .semibold)).foregroundStyle(Tone.initials("amber")).fixedSize()
        }
    }
}

@MainActor private func home(stamp: CGFloat) -> AnyView {
    AnyView(ZStack {
        Tone.ink
        OpenEnvelope(mouth: 2080, paper: Color(hex: "D6E2F0"), shade: Color(hex: "B4C6DC"), lining: Tone.ink.opacity(0.55)) {
            Cut("01-home", 0, 480, 1320, 1900, scale: 0.88).lying().at(660, 1700)
        }
        Stamp(initials: "SC", color: "coral", width: stamp, angle: 6).at(1200 - stamp / 2, 2760 - stamp / 2)
        Headline(text: "See who’d\nlove to hear\nfrom you", size: 184).headlinePlace()
    })
}

@MainActor private func people(_ caption: String, size: CGFloat) -> AnyView {
    AnyView(ZStack {
        Tone.ink
        AddressBook {
            Cut("03-picker", 0, 560, 1320, 2012, scale: 0.90).offset(x: -20)
        }
        .at(660, 2138)
        Headline(text: caption, size: size).headlinePlace()
    })
}

/// The seven frames, in store order.
@MainActor let mailFrames: [(String, AnyView)] = [
    ("01-home", home(stamp: 400)),
    ("02-person", AnyView(ZStack {
        Tone.field("coral")
        Postcard(message: "Sarah, how’s\nthe new job?\nDid you find\na place?")
            .rotationEffect(.degrees(-3)).at(660, 2290)
        Cancelled(initials: "SC", color: "coral", method: "TEXT", date: Day.ago(0), width: 330).at(1010, 2110)
        Cut("02-person", 0, 1610, 1320, 910, scale: 0.90).lying(1.1).rotationEffect(.degrees(1)).at(660, 1370)
        onField("coral", "Pick up\nright where\nyou left off", size: 184)
    })),
    ("03-people", people("No account.\nNo sign-in.\nJust your people.", size: 156)),
    ("04-log", AnyView(ZStack {
        Tone.field("teal")
        Cut("04-log", 0, 196, 1320, 1856, scale: 0.92)
            .clipShape(.rect(cornerRadius: 115, style: .continuous)).lying(1.1).at(660, 1470)
        // What logging leaves behind: the same person's page, a moment later.
        Cut("04-logged", 40, 440, 1250, 860, scale: 0.62)
            .clipShape(.rect(cornerRadius: 34, style: .continuous)).lying(1.2)
            .rotationEffect(.degrees(-2)).at(850, 2500)
        onField("teal", "Log a hello\nin two taps", size: 184)
    })),
    ("05-reminder", AnyView(ZStack {
        Tone.ink
        Phone(name: "05-lock", width: 1130).at(660, 1960)
        Headline(text: "A nudge when\nit’s time", size: 184).headlinePlace()
    })),
    ("06-widgets", AnyView(ZStack {
        Tone.field("amber")
        onField("amber", "Your circle,\nright on your\nhome screen", size: 176)
        Subline(text: "Widgets, in the size and place you like", color: Tone.initials("amber"), size: 60)
            .headlinePlace(top: 790)
        NamedWidget(cut: Cut("06-widgets", 95, 287, 1130, 523), radius: 100, name: "Who to reach out to").at(660, 1250)
        NamedWidget(cut: Cut("06-widgets", 97, 939, 526, 520), radius: 100, name: "The small one").at(358, 1910)
        NamedWidget(cut: Cut("06-widgets", 699, 939, 526, 520), radius: 100, name: "Birthdays, with Pro").at(962, 1910)
        NamedWidget(cut: Cut("06-lock", 95, 2215, 1130, 300), radius: 70, name: "On your Lock Screen, with Pro").at(660, 2480)
    })),
    ("07-stats", AnyView(ZStack {
        Tone.ink
        HelloSheet().scaleEffect(0.87).at(660, 1220)
        MixCard().at(660, 2190)
        Subline(text: "Stats are part of Pro", size: 58).at(660, 2760)
        Headline(text: "See how you’re\ndoing across all\nyour friends", size: 160).headlinePlace()
    })),
]

/// Other drawings of the same frames, for choosing between.
@MainActor let optionFrames: [(String, AnyView)] = [
    ("01-home-small-stamp", home(stamp: 250)),
    ("03-people-family", people("No account.\nNo sign-in.\nOnly friends\nand family.", size: 142)),
    ("05-reminder-mailbox", AnyView(ZStack {
        Tone.ink
        Mailbox {
            Cut("05-reminder", 24, 177, 1272, 224).clipShape(.rect(cornerRadius: 96, style: .continuous)).lying(1.4).at(660, 1890)
        }
        Headline(text: "A nudge when\nit’s time", size: 184).headlinePlace()
    })),
    ("06-widgets-phones", AnyView(ZStack {
        Tone.field("amber")
        Phone(name: "06-widgets", width: 600).at(344, 1700)
        Phone(name: "06-lock", width: 600).at(976, 1700)
        ForEach([("Home Screen", 344.0), ("Lock Screen", 976.0)], id: \.0) { name, x in
            Text(name).font(.system(size: 50, weight: .semibold)).foregroundStyle(Tone.initials("amber")).at(x, 2440)
        }
        Subline(text: "Lock Screen and birthday widgets are part of Pro", color: Tone.initials("amber"), size: 50).at(660, 2700)
        onField("amber", "Your circle,\nright on your\nhome screen", size: 176)
        Subline(text: "Widgets, in the size and place you like", color: Tone.initials("amber"), size: 60)
            .headlinePlace(top: 790)
    })),
    ("07-stats-piles", AnyView(ZStack {
        Tone.ink
        MailPiles().at(660, 1240)
        MixCard().at(660, 2190)
        Subline(text: "Stats are part of Pro", size: 58).at(660, 2760)
        Headline(text: "See how you’re\ndoing across all\nyour friends", size: 160).headlinePlace()
    })),
]
