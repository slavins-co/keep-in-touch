//
//  PerforatedEdge.swift
//  KeepInTouch
//
//  The stamp's outline (#450, DESIGN.md Components): a rectangle whose four
//  edges carry semicircle notches, like a torn postage stamp. Shared by the
//  app and the widget.
//

import SwiftUI

struct PerforatedEdge: Shape {
    /// Notch radius. DESIGN.md: 0.065 x stamp width.
    var notchRadius: CGFloat
    /// Distance between notch centers. DESIGN.md: 0.2 x stamp width.
    var pitch: CGFloat

    init(notchRadius: CGFloat, pitch: CGFloat) {
        self.notchRadius = notchRadius
        self.pitch = pitch
    }

    /// The edge for a stamp of this width, at DESIGN.md's ratios.
    init(stampWidth: CGFloat) {
        self.init(notchRadius: stampWidth * 0.065, pitch: stampWidth * 0.2)
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = notchRadius
        let columns = max(1, Int(rect.width / pitch))
        let rows = max(1, Int(rect.height / pitch))
        let stepX = rect.width / CGFloat(columns)
        let stepY = rect.height / CGFloat(rows)

        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        for i in 0..<columns {
            let cx = rect.minX + stepX * (CGFloat(i) + 0.5)
            path.addLine(to: CGPoint(x: cx - r, y: rect.minY))
            path.addArc(center: CGPoint(x: cx, y: rect.minY), radius: r,
                        startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        for j in 0..<rows {
            let cy = rect.minY + stepY * (CGFloat(j) + 0.5)
            path.addLine(to: CGPoint(x: rect.maxX, y: cy - r))
            path.addArc(center: CGPoint(x: rect.maxX, y: cy), radius: r,
                        startAngle: .degrees(270), endAngle: .degrees(90), clockwise: true)
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        for i in (0..<columns).reversed() {
            let cx = rect.minX + stepX * (CGFloat(i) + 0.5)
            path.addLine(to: CGPoint(x: cx + r, y: rect.maxY))
            path.addArc(center: CGPoint(x: cx, y: rect.maxY), radius: r,
                        startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
        }
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        for j in (0..<rows).reversed() {
            let cy = rect.minY + stepY * (CGFloat(j) + 0.5)
            path.addLine(to: CGPoint(x: rect.minX, y: cy + r))
            path.addArc(center: CGPoint(x: rect.minX, y: cy), radius: r,
                        startAngle: .degrees(90), endAngle: .degrees(270), clockwise: true)
        }
        path.closeSubpath()
        return path
    }
}
