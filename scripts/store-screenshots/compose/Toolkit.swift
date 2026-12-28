//
//  Toolkit.swift
//  App Store frames (#65): the parts every frame is built from. Stamps,
//  postmarks and colors are the app's own code (`Shared/Stamp`, `Palette`),
//  compiled in by compose.sh, so the set can't drift from the app.
//

import SwiftUI
import UIKit

enum Canvas {
    static let width: CGFloat = 1320
    static let height: CGFloat = 2868
}

enum Tone {
    static let ink = Color(hex: "1F3B63")
    static let deepInk = Color(hex: "172E4F")
    static let paper = Color(hex: "FAFAFB")
    static let stock = Color(hex: "FBFAF7")
    static let label = Color(hex: "111318")
    static let quiet = Color(hex: "5C6170")
    static let brick = Color(hex: "A8321F")

    /// A stamp field and its initials, by the names in `StampFields`.
    static func field(_ name: String) -> Color { Color(hex: StampFields.field(for: key(name)).background.light) }
    static func initials(_ name: String) -> Color { Color(hex: StampFields.field(for: key(name)).initials.light) }
    static func key(_ name: String) -> String {
        ["coral": "FF6B6B", "rose": "F38181", "pink": "FCBAD3", "lilac": "AA96DA",
         "sky": "95E1D3", "teal": "4ECDC4", "green": "6BCB77", "amber": "FFD93D"][name] ?? "AA96DA"
    }
}

extension Font {
    static func newYork(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

/// Plain captures of the running app, by file name.
@MainActor
enum Capture {
    static var folder = URL(fileURLWithPath: ".")
    private static var cache: [String: UIImage] = [:]

    static func image(_ name: String) -> UIImage {
        if let hit = cache[name] { return hit }
        guard let image = UIImage(contentsOfFile: folder.appendingPathComponent("\(name).png").path) else {
            FileHandle.standardError.write(Data("missing capture \(name).png\n".utf8))
            exit(1)
        }
        cache[name] = image
        return image
    }
}

/// Postmark dates, counted back from the day the screens were captured, so a
/// later redraw still matches what they show.
@MainActor
enum Day {
    static func ago(_ days: Int) -> String {
        let file = Capture.folder.appendingPathComponent("01-home.png").path
        let taken = (try? FileManager.default.attributesOfItem(atPath: file))?[.modificationDate] as? Date ?? Date()
        let day = Calendar.current.date(byAdding: .day, value: -days, to: taken) ?? taken
        return day.formatted(.dateTime.month(.abbreviated).day()).uppercased()
    }
}

/// Part of a real screen, cut out of its capture. `rect` is in capture pixels;
/// `scale` 1 is the capture's own size.
struct Cut: View {
    let name: String
    let rect: CGRect
    var scale: CGFloat = 1

    init(_ name: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, scale: CGFloat = 1) {
        self.name = name
        self.rect = CGRect(x: x, y: y, width: width, height: height)
        self.scale = scale
    }

    var body: some View {
        if let cut = Capture.image(name).cgImage?.cropping(to: rect) {
            Image(uiImage: UIImage(cgImage: cut))
                .resizable()
                .interpolation(.high)
                .frame(width: rect.width * scale, height: rect.height * scale)
        }
    }
}

/// A whole captured screen as a phone-shaped card.
struct Phone: View {
    let name: String
    let width: CGFloat

    var body: some View {
        let k = width / Canvas.width
        Cut(name, 0, 0, Canvas.width, Canvas.height, scale: k)
            .clipShape(.rect(cornerRadius: 165 * k, style: .continuous))
            .padding(22 * k)
            .background(Color(hex: "0B0D11"), in: .rect(cornerRadius: 185 * k, style: .continuous))
    }
}

/// A person's stamp at poster size: the app's edge and field, without the
/// hairline that only small sizes need.
struct Stamp: View {
    let initials: String
    let color: String
    let width: CGFloat
    var angle: Double = 0

    var body: some View {
        ZStack {
            PerforatedEdge(stampWidth: width).fill(Tone.stock)
            Text(initials)
                .font(.system(size: width * StampView.initialsScale, weight: .bold).width(.compressed))
                .foregroundStyle(Tone.initials(color))
                .frame(width: width * 0.76, height: width * 0.96)
                .background(Tone.field(color), in: .rect(cornerRadius: width * 0.03))
        }
        .frame(width: width, height: width * StampView.aspect)
        .compositingGroup()
        .shadow(color: .black.opacity(0.10), radius: width * 0.012, y: width * 0.006)
        .shadow(color: .black.opacity(0.18), radius: width * 0.06, y: width * 0.035)
        .rotationEffect(.degrees(angle))
    }
}

/// Paper lying on the frame: a soft contact shadow and a wider one.
struct Lying: ViewModifier {
    var lift: CGFloat = 1
    func body(content: Content) -> some View {
        content
            .compositingGroup()
            .shadow(color: .black.opacity(0.14), radius: 5 * lift, y: 3 * lift)
            .shadow(color: .black.opacity(0.24), radius: 46 * lift, y: 26 * lift)
    }
}

extension View {
    func lying(_ lift: CGFloat = 1) -> some View { modifier(Lying(lift: lift)) }

    /// Places a view by its center on the 1320 x 2868 canvas.
    func at(_ x: CGFloat, _ y: CGFloat) -> some View { position(x: x, y: y) }
}

struct Triangle: Shape {
    /// 0 points up, 1 points down.
    var down = false
    func path(in r: CGRect) -> Path {
        Path { p in
            let tip = down ? r.maxY : r.minY, base = down ? r.minY : r.maxY
            p.move(to: CGPoint(x: r.minX, y: base))
            p.addLine(to: CGPoint(x: r.maxX, y: base))
            p.addLine(to: CGPoint(x: r.midX + 34, y: tip + (down ? -24 : 24)))
            p.addQuadCurve(to: CGPoint(x: r.midX - 34, y: tip + (down ? -24 : 24)), control: CGPoint(x: r.midX, y: tip))
            p.closeSubpath()
        }
    }
}

/// Rows of the app's cancellation waves, as an envelope's printed lining.
struct Lining: View {
    let color: Color
    var line: CGFloat = 5
    var body: some View {
        CancellationLines(waves: 13).stroke(color, lineWidth: line)
    }
}

@MainActor
func write(_ view: some View, to url: URL) throws {
    let renderer = ImageRenderer(content: view.frame(width: Canvas.width, height: Canvas.height).clipped().environment(\.colorScheme, .light))
    renderer.scale = 1
    renderer.isOpaque = true
    // App Store Connect refuses an alpha channel.
    guard let image = renderer.cgImage,
          let context = CGContext(
            data: nil, width: Int(Canvas.width), height: Int(Canvas.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
          ) else { throw CocoaError(.fileWriteUnknown) }
    context.draw(image, in: CGRect(x: 0, y: 0, width: Canvas.width, height: Canvas.height))
    guard let flat = context.makeImage(), let png = UIImage(cgImage: flat).pngData() else { throw CocoaError(.fileWriteUnknown) }
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try png.write(to: url)
}
