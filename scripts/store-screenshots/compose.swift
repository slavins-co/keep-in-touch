//
//  compose.swift
//  App Store frames (#65): a caption in New York over a plain capture.
//
//  swift compose.swift <captures-dir> <output-dir> [1320x2868]
//
//  Reads frames.json beside this file: each entry's capture, caption, output
//  folder and look (ink unless it says stamp). Colors are the app's
//  own (Shared/Palette.swift); the perforated edge follows
//  Shared/Stamp/PerforatedEdge.swift. Writes PNGs with no alpha channel, as
//  App Store Connect requires.
//

import AppKit
import SwiftUI

enum Look: String, Decodable { case ink, stamp }

struct Frame: Decodable {
    let file: String
    let capture: String
    let caption: String
    let folder: String
    let look: Look?
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    static let ink = Color(hex: 0x1F3B63)
    static let paper = Color(hex: 0xFAFAFB)
    static let label = Color(hex: 0x111318)
    static let stampPaper = Color(hex: 0xFBFAF7)
}

/// A rectangle with half-round holes bitten out of every side.
struct Perforated: Shape {
    let radius: CGFloat
    let pitch: CGFloat

    func path(in rect: CGRect) -> Path {
        var holes = Path()
        func add(_ x: CGFloat, _ y: CGFloat) {
            holes.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        }
        let columns = (rect.width / pitch).rounded(), rows = (rect.height / pitch).rounded()
        for i in 0..<Int(columns) {
            let x = rect.minX + rect.width * (CGFloat(i) + 0.5) / columns
            add(x, rect.minY); add(x, rect.maxY)
        }
        for i in 0..<Int(rows) {
            let y = rect.minY + rect.height * (CGFloat(i) + 0.5) / rows
            add(rect.minX, y); add(rect.maxX, y)
        }
        return Path(rect).subtracting(holes)
    }
}

struct FrameView: View {
    let caption: String
    let capture: NSImage
    let look: Look
    let size: CGSize

    /// Everything is drawn for a 1320-wide canvas and scaled to other widths.
    private var u: CGFloat { size.width / 1320 }
    private var margin: CGFloat { 148 * u }
    private var captionHeight: CGFloat { 580 * u }

    var body: some View {
        ZStack(alignment: .topLeading) {
            look == .ink ? Color.ink : Color(hex: 0xDFE4EC)
            VStack(alignment: .leading, spacing: 0) {
                Text(caption)
                    .font(.system(size: 124 * u, weight: .bold, design: .serif))
                    .lineSpacing(-10 * u)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(look == .ink ? Color.white : Color.label)
                    .frame(width: size.width - margin - 40 * u, height: captionHeight - 98 * u, alignment: .bottomLeading)
                    .padding(.leading, margin)
                    .padding(.top, 44 * u)
                    .padding(.bottom, 54 * u)
                screen
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    private var screenHeight: CGFloat { size.height - captionHeight }

    @ViewBuilder private var screen: some View {
        switch look {
        case .ink:
            let width = size.width - margin * 2
            Image(nsImage: capture)
                .resizable().interpolation(.high)
                .frame(width: width, height: width * capture.size.height / capture.size.width)
                .clipShape(RoundedRectangle(cornerRadius: 120 * u, style: .continuous))
                .padding(.leading, margin)
        case .stamp:
            // The whole screen as a stamp: white border, perforated edge.
            let border = 54 * u
            let height = screenHeight - 84 * u
            let inner = height - border * 2
            let innerWidth = inner * capture.size.width / capture.size.height
            Image(nsImage: capture)
                .resizable().interpolation(.high)
                .frame(width: innerWidth, height: inner)
                .overlay(Rectangle().stroke(Color(hex: 0xA9AFBB), lineWidth: 2 * u))
                .padding(border)
                .background(Color.stampPaper)
                .clipShape(Perforated(radius: 17 * u, pitch: 56 * u))
                .shadow(color: .black.opacity(0.22), radius: 26 * u, y: 10 * u)
                .frame(width: size.width)
        }
    }
}

@MainActor func render(_ view: some View, size: CGSize, to url: URL) throws {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    renderer.isOpaque = true
    guard let image = renderer.cgImage,
          let context = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
          ) else { throw CocoaError(.fileWriteUnknown) }
    context.draw(image, in: CGRect(origin: .zero, size: size))
    guard let flat = context.makeImage(),
          let png = NSBitmapImageRep(cgImage: flat).representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    try png.write(to: url)
}

let arguments = CommandLine.arguments
guard arguments.count >= 3 else {
    print("usage: swift compose.swift <captures-dir> <output-dir> [WIDTHxHEIGHT]")
    exit(64)
}
let captures = URL(fileURLWithPath: arguments[1]), output = URL(fileURLWithPath: arguments[2])
let parts = (arguments.count > 3 ? arguments[3] : "1320x2868").split(separator: "x").compactMap { Double($0) }
guard parts.count == 2 else { print("size is WIDTHxHEIGHT"); exit(64) }
let size = CGSize(width: parts[0], height: parts[1])
let manifest = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("frames.json")
let frames = try JSONDecoder().decode([Frame].self, from: Data(contentsOf: manifest))

var missing = 0
for frame in frames {
    let source = captures.appendingPathComponent("\(frame.capture).png")
    guard let rep = NSImageRep(contentsOf: source) else {
        print("missing \(source.lastPathComponent)")
        missing += 1
        continue
    }
    rep.size = CGSize(width: rep.pixelsWide, height: rep.pixelsHigh)
    let image = NSImage(size: rep.size)
    image.addRepresentation(rep)
    // simctl's own screenshots carry an alpha channel; the plain set is
    // uploadable too, so write those back flat.
    if rep.hasAlpha {
        try MainActor.assumeIsolated {
            try render(Image(nsImage: image).resizable().frame(width: rep.size.width, height: rep.size.height), size: rep.size, to: source)
        }
    }
    let folder = output.appendingPathComponent(frame.folder)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try MainActor.assumeIsolated {
        try render(
            FrameView(caption: frame.caption, capture: image, look: frame.look ?? .ink, size: size),
            size: size, to: folder.appendingPathComponent("\(frame.file).png")
        )
    }
    print("composed \(frame.folder)/\(frame.file)")
}
exit(missing == 0 ? 0 : 1)
