//
//  CancelledStampView.swift
//  KeepInTouch
//
//  The person's stamp on detail, cancelled by the newest touch's postmark
//  (#454, P5; DESIGN.md Iconography, the postmark): ring 0.85 x the stamp's
//  width, the stamp shifted 0.5 x width to the trailing side, the ring's top
//  at 0.62 x width, so the ring sits over the stamp's lower leading edge and
//  the lines run across it and off its trailing edge. Nothing logged: the
//  stamp alone. Hidden from VoiceOver; the status lines say the same.
//

import SwiftUI

struct CancelledStampView: View {
    let cnIdentifier: String?
    let displayName: String
    let avatarColor: String
    let width: CGFloat
    let postmark: PostmarkContent?

    static let ringScale: CGFloat = 0.85
    static let stampShift: CGFloat = 0.5
    static let ringTop: CGFloat = 0.62

    var body: some View {
        if let postmark {
            ZStack(alignment: .topLeading) {
                stamp
                    .padding(.leading, width * Self.stampShift)
                PostmarkView(method: postmark.method, date: postmark.date, size: width * Self.ringScale)
                    .padding(.top, width * Self.ringTop)
            }
            .accessibilityHidden(true)
        } else {
            stamp
        }
    }

    private var stamp: some View {
        ContactStampView(cnIdentifier: cnIdentifier, displayName: displayName, avatarColor: avatarColor, width: width)
    }
}
