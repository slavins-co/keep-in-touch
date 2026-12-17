//
//  CancellationLines.swift
//  KeepInTouch
//
//  The wavy cancellation lines that run off a postmark (#454, P5; DESIGN.md
//  Iconography, the postmark). Ported from `DLCancelLines` on `design-lab`.
//

import SwiftUI

struct CancellationLines: Shape {
    var waves = 3

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard waves > 0, rect.width > 0, rect.height > 0 else { return path }
        let gap = rect.height / CGFloat(waves + 1)
        let step: CGFloat = 2
        for wave in 1...waves {
            let y = rect.minY + gap * CGFloat(wave)
            path.move(to: CGPoint(x: rect.minX, y: y))
            var x = rect.minX
            while x <= rect.maxX {
                let phase = (x - rect.minX) / rect.height * .pi * 2.4
                path.addLine(to: CGPoint(x: x, y: y + sin(phase) * gap * 0.22))
                x += step
            }
        }
        return path
    }
}
