//
//  PostmarkView.swift
//  KeepInTouch
//
//  The dated cancellation on a stamp (#454, P5; DESIGN.md Iconography, the
//  postmark): an ink double ring, the method over a short rule and the date,
//  rotated -9 degrees, with three wavy cancellation lines. Ported from
//  `DLPostmarkView` on `design-lab`. Decorative: hidden from VoiceOver, the
//  status body says the same in words.
//

import SwiftUI

struct PostmarkView: View {
    /// Uppercased method word, "TEXT".
    let method: String
    /// Uppercased date, "NOV 21" or "NOV 2025".
    let date: String
    /// The ring's diameter.
    let size: CGFloat
    var showsLines = true
    var color: Color = Palette.ink

    static let rotation: Angle = .degrees(-9)

    var body: some View {
        HStack(spacing: -size * 0.08) {
            ZStack {
                Circle().stroke(color, lineWidth: max(1, size * 0.035))
                Circle().stroke(color, lineWidth: max(0.6, size * 0.018)).padding(size * 0.09)
                VStack(spacing: size * 0.03) {
                    // Narrower than the date line: the method sits higher,
                    // where the inner ring's chord is shorter, so a long word
                    // ("IN PERSON") shrinks instead of touching the ring.
                    Text(method)
                        .font(.system(size: size * 0.15, weight: .bold).width(.condensed))
                        .frame(maxWidth: size * 0.62)
                    Rectangle().frame(width: size * 0.5, height: max(0.6, size * 0.018))
                    Text(date)
                        .font(.system(size: size * 0.19, weight: .heavy).width(.compressed))
                        .monospacedDigit()
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: size * 0.7)
                .foregroundStyle(color)
            }
            .frame(width: size, height: size)
            if showsLines {
                CancellationLines()
                    .stroke(color, lineWidth: max(1, size * 0.03))
                    .frame(width: size * 1.1, height: size * 0.62)
            }
        }
        .rotationEffect(Self.rotation)
        .accessibilityHidden(true)
    }
}
