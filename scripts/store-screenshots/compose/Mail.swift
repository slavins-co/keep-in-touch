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
            Stamp(initials: initials, color: color, width: 150).padding(24)
        }
        .frame(width: 620, height: 450)
        .lying(0.5)
        .rotationEffect(.degrees(angle))
        .at(x, y)
    }

    var body: some View {
        ZStack {
            Ellipse().fill(Tone.deepInk).frame(width: 2100, height: 720).at(660, 2900)
            // The post, then the flag on its arm.
            Rectangle().fill(LinearGradient(colors: [Color(hex: "C9A27A"), Color(hex: "9C7750")], startPoint: .leading, endPoint: .trailing))
                .frame(width: 210, height: 640).at(600, 2560)
            UnevenRoundedRectangle(bottomTrailingRadius: 14, topTrailingRadius: 14).fill(Color(hex: "D9705C"))
                .frame(width: 160, height: 120).at(1165, 900)
            RoundedRectangle(cornerRadius: 10).fill(Color(hex: "B95442")).frame(width: 34, height: 560).at(1090, 1120)
            Circle().fill(shade).frame(width: 62, height: 62).at(1090, 1370)
            // The box: shell, rim, inside.
            arch(960, 1290).fill(steel).frame(width: 960, height: 1290).lying(1.2).at(600, 1455)
            arch(860, 1200).fill(shade).frame(width: 860, height: 1200).at(600, 1470)
            arch(820, 1170).fill(dark).frame(width: 820, height: 1170).at(600, 1475)
            ZStack {
                letter("teal", "GA", 720, 1360, 8)
                letter("coral", "SC", 590, 1530, -5)
            }
            .mask(arch(820, 1170).frame(width: 820, height: 1170).at(600, 1475))
            // The door, folded down toward you.
            UnevenRoundedRectangle(bottomLeadingRadius: 300, bottomTrailingRadius: 300).fill(steel)
                .overlay { UnevenRoundedRectangle(bottomLeadingRadius: 270, bottomTrailingRadius: 270).stroke(shade, lineWidth: 7).padding(30) }
                .frame(width: 980, height: 330).lying(0.9).at(600, 2245)
            RoundedRectangle(cornerRadius: 12).fill(shade).frame(width: 960, height: 26).at(600, 2086)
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

/// The sample people and how often each was reached in 90 days, by the same
/// sum as `StoreScreenshotSeeder.routineHistory`.
enum Friends {
    private static let colors = ["coral", "teal", "sky", "rose", "lilac", "pink", "amber", "green"]
    private static let people: [(String, Int, Int)] = [
        ("SC", 0, 0), ("GA", 26, 30), ("LC", 7, 7), ("ER", 14, 13), ("MN", 26, 27), ("JN", 14, 10), ("AB", 7, 2),
        ("LR", 14, 8), ("EL", 14, 6), ("NP", 14, 4), ("LG", 14, 2), ("AS", 7, 1), ("CK", 7, 1), ("HB", 26, 21),
        ("LC", 26, 18), ("JA", 26, 15), ("SK", 26, 12), ("ML", 26, 9), ("OT", 26, 6), ("EW", 26, 3), ("PH", 80, 70),
        ("AH", 80, 61), ("IM", 80, 40), ("BW", 80, 33), ("HY", 80, 22), ("CM", 80, 12),
    ]
    /// One entry per hello, in the order they happened, newest first.
    static let hellos: [(initials: String, color: String)] = people.enumerated().flatMap { index, person in
        let days = person.1 == 0 ? [14, 31, 46, 60, 75] : Array(stride(from: person.2, through: 89, by: person.1))
        return days.map { (day: $0, initials: person.0, color: colors[index % colors.count], index: index) }
    }
    .sorted { ($0.day, $0.index) < ($1.day, $1.index) }
    .map { ($0.initials, $0.color) }
}

/// One stamp for every hello in the last 90 days: whose it was.
struct HelloSheet: View {
    var body: some View {
        VStack(spacing: 5) {
            ForEach(0..<10, id: \.self) { row in
                HStack(spacing: 5) {
                    ForEach(0..<13, id: \.self) { column in
                        let index = row * 13 + column
                        if index < Friends.hellos.count {
                            Stamp(initials: Friends.hellos[index].initials, color: Friends.hellos[index].color, width: 87)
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
        Cut("07-mix", 28, 1494, 1264, 1118, scale: 0.76)
            .clipShape(.rect(cornerRadius: 40, style: .continuous)).lying(1.2)
    }
}

/// Mail in five piles, as high as the share of hellos each stands for. The
/// top letter of each is addressed to one of the sample people.
struct MailPiles: View {
    private let friends = [("SC", "coral"), ("GA", "teal"), ("MN", "lilac"), ("JN", "pink"), ("NP", "teal")]

    var body: some View {
        HStack(alignment: .bottom, spacing: 16) {
            ForEach(Array(Mix.all.enumerated()), id: \.element.id) { index, mix in
                VStack(spacing: 18) {
                    Text("\(mix.percent)%").font(.newYork(70)).foregroundStyle(.white)
                    pile(mix, friend: friends[index])
                    Text(mix.method).font(.system(size: 44, weight: .semibold)).foregroundStyle(Tone.field(mix.color)).fixedSize()
                }
                .frame(width: 228)
            }
        }
    }

    private func pile(_ mix: Mix, friend: (String, String)) -> some View {
        let count = max(1, Int((Double(mix.percent) / 2.5).rounded()))
        return ZStack(alignment: .bottom) {
            ForEach(0..<count, id: \.self) { i in
                ZStack {
                    Rectangle().fill(Tone.field(mix.color))
                    Triangle(down: true).stroke(Tone.initials(mix.color).opacity(0.35), lineWidth: 3).frame(height: 76).frame(maxHeight: .infinity, alignment: .top)
                    if i == count - 1 {
                        Stamp(initials: friend.0, color: friend.1, width: 62).offset(x: 66, y: 22)
                    }
                }
                .frame(width: 216, height: 144)
                .shadow(color: .black.opacity(0.35), radius: 5, y: -2)
                .rotationEffect(.degrees([0.8, -1.2, 0.4, 1.4, -0.6][i % 5]))
                .offset(x: CGFloat([0, 5, -4, 3, -5][i % 5]), y: -CGFloat(count - 1 - i) * 46)
            }
        }
        .frame(width: 228, height: 144 + CGFloat(count - 1) * 46, alignment: .bottom)
    }
}

/// Where a finger goes, and in what order.
struct Tap: View {
    let number: Int
    var body: some View {
        ZStack {
            Circle().fill(Tone.initials("teal").opacity(0.16)).frame(width: 210, height: 210)
            Circle().stroke(Tone.initials("teal"), lineWidth: 9).frame(width: 210, height: 210)
            Text("\(number)").font(.newYork(60)).foregroundStyle(.white)
                .frame(width: 88, height: 88).background(Tone.initials("teal"), in: .circle)
                .offset(x: -96, y: -58)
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
            Cut("03-picker", 0, 536, 1320, 2036, scale: 0.88).offset(x: -14)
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
    ("03-people", people("No account.\nNo sign-in.\nJust your people.", size: 150)),
    ("04-log", AnyView(ZStack {
        Tone.field("teal")
        Cut("04-log", 0, 196, 1320, 1330, scale: 0.94)
            .clipShape(.rect(cornerRadius: 115, style: .continuous)).lying(1.1).at(660, 1395)
        Tap(number: 1).at(481, 1484)
        Tap(number: 2).at(1096, 892)
        // What logging leaves behind, from the same person's page.
        Cut("04-logged", 40, 1060, 1180, 220, scale: 0.94).padding(.vertical, 34).padding(.leading, 6).padding(.trailing, 24)
            .background(Tone.paper).lying(0.9).at(660, 2440)
        Cancelled(initials: "SC", color: "coral", method: "CALL", date: Day.ago(0), width: 170).at(1158, 2325)
        onField("teal", "Log a hello\nin two taps", size: 184)
    })),
    ("05-reminder", AnyView(ZStack {
        Tone.ink
        Mailbox {
            Cut("05-reminder", 24, 177, 1272, 224).clipShape(.rect(cornerRadius: 96, style: .continuous)).lying(1.4).at(660, 1890)
        }
        Headline(text: "A nudge when\nit’s time", size: 184).headlinePlace()
    })),
    ("06-widgets", AnyView(ZStack {
        Tone.field("amber")
        Phone(name: "06-widgets", width: 1190).at(660, 2240)
        Tone.field("amber").frame(width: 1320, height: 460).at(660, 2660)
        // The other two sit on the Lock Screen.
        Cut("06-lock", 70, 2215, 1180, 300, scale: 1.06).clipShape(.rect(cornerRadius: 82, style: .continuous)).lying(1.4).at(660, 2440)
        VStack(alignment: .leading, spacing: 8) {
            Text("And on your Lock Screen.").font(.newYork(66)).foregroundStyle(Tone.initials("amber"))
            Text("Birthday and Lock Screen widgets come with Pro").font(.newYork(48, .medium)).foregroundStyle(Tone.initials("amber").opacity(0.85))
        }
        .fixedSize().headlinePlace(top: 2640)
        onField("amber", "Your circle,\nright on your\nhome screen", size: 176)
        Subline(text: "Widgets, big and small", color: Tone.initials("amber"), size: 66).headlinePlace(top: 800)
    })),
    ("07-stats", AnyView(ZStack {
        Tone.ink
        MailPiles().at(660, 1240)
        MixCard().at(660, 2215)
        Subline(text: "Stats are part of Pro", size: 58).at(660, 2760)
        Headline(text: "See how you’re\ndoing across all\nyour friends", size: 160).headlinePlace()
    })),
]

/// Other drawings of the same frames, for choosing between.
@MainActor let optionFrames: [(String, AnyView)] = [
    ("01-home-small-stamp", home(stamp: 250)),
    ("03-people-family", people("No account.\nNo sign-in.\nOnly friends\nand family.", size: 142)),
    ("05-reminder-lock", AnyView(ZStack {
        Tone.ink
        // From below the date down: the simulator prints the wrong weekday.
        Cut("05-lock", 0, 330, 1320, 2538, scale: 0.90).clipShape(UnevenRoundedRectangle(topLeadingRadius: 120, topTrailingRadius: 120, style: .continuous)).lying(1.2).at(660, 1802)
        Cut("05-lock", 42, 2234, 1236, 226, scale: 1.04).clipShape(.rect(cornerRadius: 100, style: .continuous)).lying(1.8).at(660, 2476)
        Headline(text: "A nudge when\nit’s time", size: 184).headlinePlace()
    })),
    ("06-widgets-cards", AnyView(ZStack {
        Tone.field("amber")
        onField("amber", "Your circle,\nright on your\nhome screen", size: 176)
        Subline(text: "Widgets, big and small", color: Tone.initials("amber"), size: 66).headlinePlace(top: 800)
        NamedWidget(cut: Cut("06-widgets", 95, 287, 1130, 523), radius: 100, name: "Who to reach out to").at(660, 1290)
        NamedWidget(cut: Cut("06-widgets", 97, 939, 526, 520), radius: 100, name: "The short list").at(358, 1950)
        NamedWidget(cut: Cut("06-widgets", 699, 939, 526, 520), radius: 100, name: "Birthdays, with Pro").at(962, 1950)
        NamedWidget(cut: Cut("06-lock", 95, 2215, 1130, 300), radius: 70, name: "On your Lock Screen, with Pro").at(660, 2510)
    })),
    ("07-stats-hellos", AnyView(ZStack {
        Tone.ink
        HelloSheet().scaleEffect(0.93).at(660, 1255)
        MixCard().at(660, 2215)
        Subline(text: "Stats are part of Pro", size: 58).at(660, 2760)
        Headline(text: "See how you’re\ndoing across all\nyour friends", size: 160).headlinePlace()
    })),
]
