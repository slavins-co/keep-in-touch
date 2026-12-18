//
//  CancelledStampView.swift
//  KeepInTouch
//
//  The person's stamp on detail, cancelled by the newest touch's postmark
//  (#454, P5; DESIGN.md Iconography, the postmark): ring 0.85 x the stamp's
//  width, the stamp shifted 0.5 x width to the trailing side, the ring's top
//  at 0.62 x width, so the ring sits over the stamp's lower leading edge and
//  the lines run across it and off its trailing edge. Nothing logged: the
//  stamp alone. Circle mode (#518): the avatar alone, no postmark and no
//  shift, as when nothing is logged. Hidden from VoiceOver; the status lines say the same.
//

import SwiftUI

struct CancelledStampView: View {
    let cnIdentifier: String?
    let displayName: String
    let avatarColor: String
    let width: CGFloat
    let postmark: PostmarkContent?
    /// True while the postmark changes because of a landing (P37): the new
    /// ring flies in. Otherwise a change (undo, delete) cross-fades.
    var isLanding = false
    /// The touch the ring records, so each landing inserts a new ring even
    /// when two touches read the same. Nil uses the postmark's text.
    var postmarkEventID: UUID?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.avatarStyle) private var avatarStyle

    static let ringScale: CGFloat = 0.85
    static let stampShift: CGFloat = 0.5
    static let ringTop: CGFloat = 0.62

    var body: some View {
        if let postmark, avatarStyle == .stamp {
            ZStack(alignment: .topLeading) {
                stamp
                    .padding(.leading, width * Self.stampShift)
                PostmarkView(method: postmark.method, date: postmark.date, size: width * Self.ringScale)
                    // A new identity per postmark, so the old ring fades out
                    // underneath while the new one lands (P37).
                    .id(postmarkEventID.map(AnyHashable.init) ?? AnyHashable(postmark))
                    .transition(PostmarkLanding.transition(
                        isLanding: isLanding,
                        reduceMotion: reduceMotion,
                        ringSize: width * Self.ringScale
                    ))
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

/// The signature moment (H4, P37; motion.md): the new postmark starts at
/// scale 1.25, opacity 0, 5 degrees past its resting -9, offset up and to the
/// leading side by 0.15 x its size, and springs home with `Motion.postmark`.
/// The previous ring fades out underneath. Reduce Motion: a cross-fade only.
enum PostmarkLanding {
    static let startScale: CGFloat = 1.25
    static let extraRotation: Double = -5
    static let offsetFraction: CGFloat = 0.15

    /// The animation the landing runs in, `Motion.fade` with Reduce Motion.
    static func animation(reduceMotion: Bool) -> Animation {
        reduceMotion ? Motion.fade : Motion.postmark
    }

    static func transition(isLanding: Bool, reduceMotion: Bool, ringSize: CGFloat) -> AnyTransition {
        guard isLanding, !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .modifier(
                active: Flight(progress: 1, ringSize: ringSize),
                identity: Flight(progress: 0, ringSize: ringSize)
            ),
            removal: .opacity
        )
    }

    /// `progress` 1 is the start of the flight, 0 the resting ring.
    struct Flight: ViewModifier {
        let progress: CGFloat
        let ringSize: CGFloat

        func body(content: Content) -> some View {
            content
                .rotationEffect(.degrees(PostmarkLanding.extraRotation * progress))
                .scaleEffect(1 + (PostmarkLanding.startScale - 1) * progress)
                .offset(
                    x: -PostmarkLanding.offsetFraction * ringSize * progress,
                    y: -PostmarkLanding.offsetFraction * ringSize * progress
                )
                .opacity(1 - progress)
        }
    }
}
