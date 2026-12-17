# Keep In Touch motion

Rules for anything that moves. Linked from `design/DESIGN.md`. The tokens live in `Motion` in `StayInTouch/StayInTouch/UI/Motion.swift`, next to `MotionPolicy` and the `.motion(_:value:fadeWhenReduced:)` helper, which take a token and apply the Reduce Motion rule (#448). `DS.Motion` (bare durations used with `.easeInOut`) is retired. The widget doesn't animate, so it has no `Motion`.

Deployment target: iOS 26 (R1.1, since #445). Nothing below needs a fallback, glass included.

Worked example: `~/Developer/slavins-co/package-tracker/design/motion.md` (Inbound).

## Tokens

```swift
enum Motion {
    /// Toggles, expand and collapse, the select-mode bar, text changing in place.
    static let quick = Animation.smooth(duration: 0.25)
    /// Banners, toasts, the onboarding-to-Home switch, tour steps.
    static let standard = Animation.smooth(duration: 0.3)
    /// Larger reveals: Stats, custom panels. System sheets keep system timing.
    static let sheet = Animation.smooth(duration: 0.35)
    /// The signature moment: the postmark landing on the stamp.
    static let postmark = Animation.spring(duration: 0.3, bounce: 0)
    /// Fades nobody triggers directly, and every Reduce Motion cross-fade.
    static let fade = Animation.easeOut(duration: 0.2)
}
```

`Animation.smooth(duration:)` is a spring with no bounce (`extraBounce` defaults to 0); `Animation.spring(duration:bounce:)` takes bounce 0 explicitly. Both signatures are checked against the iOS 27.2 SDK's SwiftUICore interface. The names and values follow H4 and the template; shipped in #448, and `MotionPolicyTests` pins them.

## Rules

1. **Purpose gate.** Every animation names its job: continuity, feedback, or the one signature moment. If it has no job, it doesn't animate. Frequent actions get no motion. The signature moment is the one exception: logging is the app's most frequent action, but the landing plays only when logging from person detail, lasts about 0.3 s and never blocks input (H4).
2. **Tokens, not numbers.** Use `Motion.quick`, `.standard`, `.sheet`, `.postmark` and `.fade`. Never inline a duration. Don't use `.snappy` as a token: it carries a small bounce (0.15).
3. **Springs for anything touched, with bounce 0.** Bounce 0.15-0.3 only on the release of a flick or throw, never above 0.4. Linear timing is for spinners only. `.easeOut` is only for fades nobody triggers directly (`Motion.fade`). The old `.easeInOut(duration:)` calls (select-mode bar, settings expand, toasts, tour, Stats) moved to the springs in #448.
4. **Always interruptible.** Don't sequence with `DispatchQueue.asyncAfter` or a `Task.sleep` sized to an animation (the onboarding finish did until #448); use `withAnimation(_:completionCriteria:_:completion:)`, `PhaseAnimator` or `KeyframeAnimator`. Never block input during a transition.
5. **Gestures track the finger 1:1** (`.interactiveSpring` while dragging), then hand their velocity to a spring on release. Home's swipe to log is the system's and already does this.
6. **Spatial continuity.** Person detail is a sheet, so it opens and closes as a system sheet. No zoom from the row is proposed. For in-screen morphs, use `matchedGeometryEffect` with one visible source per id. Exit the way you entered.
7. **Change in place.** Numbers use `.contentTransition(.numericText())` with `Motion.quick`: the days column after a log, the detail status lines, the contact picker count. Symbols use `.contentTransition(.symbolEffect(.replace))`.
8. **Liquid Glass (iOS 26+):** system components first: toolbars, sheets, the tab bar and the scroll-edge effect under `safeAreaBar`. The app adds no custom glass in this spec.
9. **Haptics** fire at the moment that causes them, never on their own, and only after the write succeeds (I2). `sensoryFeedback`: `.selection` for ticks, `.impact` for a snap or commit, `.success` or `.error` for an outcome. On person detail the postmark's `.impact(weight: .medium)` is the log path's only haptic (it replaced `Haptics.success()` in #473), so one log gives one haptic.
10. **Reduce Motion ships in the same change.** Large motion becomes a `Motion.fade` cross-fade or nothing, and symbol effects use `.symbolEffectsRemoved(reduceMotion)`. The toasts, the select-mode bar, contact settings expand and (since #448) the quick-action Undo and import toasts (one toast since #452) fade (opacity only, `Motion.fade`) with Reduce Motion on, through `MotionPolicy.transition(edge:reduceMotion:)` and `.motion(_:value:fadeWhenReduced: true)`; without `fadeWhenReduced` a change simply appears. System sheets, the navigation push and swipe actions keep their system timing with Reduce Motion on (stock, not ours to change). Check system transitions with Reduce Motion on; don't assume.
11. **One entrance per screen**, at most 250 ms as perceived. Working screens get no staggered chains. None is proposed.
12. **Done means recorded.** Record the flow, take frames at its start, middle and end, record one more run with a tap mid-transition, then repeat with Reduce Motion on (recipe below). Frame review is a smoke test for broken or jumpy motion. It doesn't judge feel.

## The signature moment: the postmark lands (H4)

| | |
|---|---|
| Where | Person detail only. Nowhere else has a stamp and a postmark on screen together (H3). |
| Trigger | The log sheet's save succeeds and the sheet finishes closing (start it from the sheet's `onDismiss` when a landing is pending, so the user sees it). Not on quick actions: the user is in Messages or Phone when that touch logs, so the new postmark is simply in place on return. Not for bulk log, the Home swipe, Siri, the notification action or widgets. |
| Motion | The new postmark starts at scale 1.25, opacity 0, rotated -14 degrees and offset up and to the leading side by 0.15 x its size, then springs to scale 1, opacity 1, -9 degrees, no offset, with `Motion.postmark`. The previous postmark fades out underneath in the same spring. The stamp doesn't move. |
| Haptic | `.sensoryFeedback(.impact(weight: .medium), trigger:)` on a value bumped by the landing's completion, with `completionCriteria: .logicallyComplete` so it lands at contact, not at the end of the settle. |
| Reduce Motion | The new postmark cross-fades in over the old one with `Motion.fade`; no scale, rotation or offset. The haptic stays. |
| Undo | Undoing or deleting the latest touch swaps the postmark back to the previous one (or to none) with `Motion.fade`. No landing, no new haptic. |
| VoiceOver | The postmark is hidden. The status lines change in place and carry the news. |
| Interrupted | A tap or scroll during the landing goes through; the spring retargets. Opening the log sheet again mid-landing jumps the postmark to its end state. |

Shipped in #473 (`PostmarkLanding` in `CancelledStampView.swift`; the hold in `PersonDetailViewModel.logTouchFromSheet`). Recordings are in the PR. The status lines wait for the same `onDismiss` (`shownStatusPerson`, a display snapshot). On the first-ever log the stamp slides to make room for its first ring, inside the same spring; after that it stays put.

## Flows

The table describes what `main` ships after the redesign (`ae362f2`, 2026-12-17). "Today" in the Status column means shipped, with the PR that shipped it.

| Flow | Motion | Job | Token | Reduce Motion | Status |
|---|---|---|---|---|---|
| Log from person detail | Log sheet closes, then the postmark lands; impact haptic at contact | Signature, feedback | `Motion.postmark` | Cross-fade, haptic stays | Today (#473); the status lines change in place with the landing |
| Detail status lines after a log | Text changes in place, `numericText` | Feedback | `Motion.quick` | No animation | Today (#448) |
| Quick action (Message, Call, FaceTime, Email) | The Undo toast arrives from the bottom, above the Log button; the postmark is in place on return | Feedback | `Motion.standard` | Opacity only | Today (#448, #452) |
| Undo or delete the latest touch | Postmark swaps back | Continuity | `Motion.fade` | Same | Today (#473) |
| Log from Home (swipe, context menu, VoiceOver action) | System swipe, log sheet, success haptic and toast at save; the list update waits for the sheet's `onDismiss`, then the row moves between sections and the headline count and days number change in place (`numericText`) | Continuity, feedback | System; `Motion.quick` for the move and numbers | `Motion.fade` cross-fade | Today (#474, P38) |
| Bulk log commit | Sheet closes, success haptic, toast | Feedback | System | System | Today |
| Enter and leave select mode | Commit bar (in `safeAreaBar`, above the tab bar) from the bottom with opacity; selection haptic | Continuity | `Motion.quick` | Opacity only | Today (#444, #448; the bar's new place since #457) |
| Open and close person detail | System sheet | Continuity | System | System: same timing with Reduce Motion on | Today |
| Contact settings expand | Opacity and slide | Continuity | `Motion.quick` | Opacity only | Today (#444, #448) |
| Success, Undo and error toasts | From the bottom with opacity (from the top on onboarding and the fresh-start cover) | Feedback | `Motion.standard` | Opacity only | Today (#444, #448, #452) |
| Onboarding step to step | System navigation push under one progress bar, which sits over the stack and fills in place | Continuity | System push; `Motion.quick` for the bar | System push; the bar jumps | Today (#448) |
| Onboarding root swap after import | The stack is rebuilt with notifications as its root: cross-fade | Continuity | `Motion.fade` | Same | Today |
| Onboarding to Home | The bar fills, then the root cross-fades to Home once `withAnimation(Motion.standard, completionCriteria: .logicallyComplete)` completes | Continuity | `Motion.standard` | `Motion.fade` | Today (#448; before, a 0.2 s ease-out after a `Task.sleep`) |
| Onboarding finish | Success haptic when notifications were granted; once the finish runs, the button is a disabled capsule with a spinner and "Finishing setup" (the arrow and its checkmark replace are gone, P22) | Feedback | System | Same | #464 |
| Paywall purchase | Success haptic when Pro turns on | Feedback | none | none | Today |
| Pull to refresh | System `refreshable` | Feedback | System | System | Today |
| Swipe actions, context menus | System | Feedback | System | System | Today |
| Fresh start | System full-screen cover | Continuity | System | System | Today |
| Tour steps | Cross-fade; the step card's progress fills with the step | Continuity | `Motion.standard` | Opacity; progress jumps | Today (#444, #448) |
| Stats reveal | Animated reveal | Continuity | `Motion.sheet` | No animation | Today (#444, #448) |
| Section index scroll (Contacts, Add Contacts) | Scroll to the letter | Continuity | `Motion.quick` | No animation | Today (#448) |
| Contact picker selection | Count changes in place, selection haptic | Feedback | `Motion.quick` | No animation | Today |

Not proposed: a zoom from a Home row into person detail (detail is a sheet; rule 6), any entrance animation on Home, motion on the onboarding stamps.

## Recording recipe (rule 12)

`simctl` writes a frame only when the screen changes (variable frame rate), so find transitions by frame timestamps, not by frame number. The audit's simulator is `iPhone 18 Pro`.

```bash
D=<simulator udid>
xcrun simctl io $D recordVideo --codec=h264 --force flow.mov &   # stop with: kill -INT $!
# tap, wait, tap back; then:
ffprobe -v error -select_streams v -show_entries frame=pts_time -of csv=p=0 flow.mov > times.txt
# frames closer than 0.1 s apart form one transition; pick its first, middle and last
ffmpeg -i flow.mov -vf "select='eq(n\,1)+eq(n\,48)+eq(n\,97)',scale=240:-1,tile=3x1" -frames:v 1 -vsync 0 strip.png
```

- **Mid-transition tap:** send the second tap straight after the first. One continuous burst of frames means it landed mid-transition. For the signature moment, tap the stamp area or scroll during the landing.
- **Reduce Motion:** `xcrun simctl spawn $D defaults write com.apple.Accessibility ReduceMotionEnabled -bool true`, then relaunch. Set it back to `false` afterwards; other sessions share simulators.
- **Start jumps:** crop to the region that moves (for the postmark, the detail's top-trailing corner, for example `crop=iw*0.45:ih*0.22:iw*0.55:ih*0.08`) and compare frame 0 with frames 1-3.
- **Haptics** don't show on video. Check the `sensoryFeedback` trigger in a unit test or on a device.
- **Hitches:** use `xctrace` on a device or the Mac. The Simulator leaves the hitch lanes empty.
