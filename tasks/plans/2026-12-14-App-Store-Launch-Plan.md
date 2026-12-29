---
title: Keep In Touch - App Store Launch Plan
status: in-progress  # 2026-12-17: phases 1, 2 and 2.5 (redesign) done; phase 3 release path is next
created: 2026-12-14
owner: Brad
---

# Keep In Touch - App Store Launch Plan

## Summary

Get Keep In Touch from a paused TestFlight build to a polished v1.0 live on the App Store. The 2026-12-14 audit found the app builds clean on Xcode 27.2 and passes its suite, with no crashes and no rejection-grade code beyond a short list. Ten launch-blocker findings remain: the TestFlight Pro grant would hide the paywall from App Review, false "Today / All good" data after onboarding, duplicate imports, a contacts-sync failure mode, the analytics opt-out leak, an out-of-date privacy policy and no support contact, store settings (iPhone-only, purpose string, encryption key), the privacy manifest, and the App Store Connect steps. The polish work is a redesign of onboarding (Brad's top priority), iconography, Home, person detail and the paywall, plus dark-mode contrast. Brad merges in order, does the App Store Connect steps, and submits.

**2026-12-15:** every phase 1 and 2 PR is merged (`origin/main` at `bd4f80d`; no open PRs). The bespoke redesign (`tasks/plans/2026-12-15-redesign-implementation.md`, 29 PRs) is now phase 2.5 and runs before the release path. App Store screenshots (#65) and the app icon (#389, the redesign's P35) wait for it.

**2026-12-17:** phase 2.5 is done (the redesign merged through #515). Next: Brad's device checks from the redesign plan's Stage G, then phase 3. #389 closes after the icon device check; #65 screenshots can start once #513's AX 5 fixes land or are deferred.

Rough range to live: 1 to 3 weeks of calendar time. The code side depends on how many polish PRs land before submission. App Review typically takes 1 to 3 days [ASSUMPTION: typical recent turnaround, not measured for this app].

## Decisions

| Decision | Claude's recommendation (main pro / main con) | Brad's change |
|---|---|---|
| Deployment target | Keep iOS 17.0 for launch (#383 post-launch). Pro: no user-visible gain from raising it, and less project churn now. Con: keeps some availability branches a bit longer. | |
| Liquid Glass adoption | Adopt through native components (NavigationStack, List, system sheets, toolbars, `.searchable`); no compatibility opt-out (iOS 27 ignores it). Pro: the platform does the work, and it reads native. Con: the custom chrome has to go, which is what the redesign units do. | |
| Device family | iPhone-only for v1 (#400). Pro: no iPad layout or iPad screenshots to build, and iPad can be added later. Con: iPad users can't install it at launch. | |
| TestFlight Pro grant | Compile-time `BETA_PRO` flag on a separate Beta archive (#394). Pro: App Review sees the paywall and Restore. Con: two archives per release. Alternative: drop the grant (sandbox purchases are free for testers). | |
| Testing & Debug section | Keep Demo Mode as "Try with sample data"; compile Send Test Notification out of Release (#408). Pro: reviewers and new users can see a full app without their contacts. Con: Demo Mode stays a supported feature. | |
| TelemetryDeck | Keep, with the opt-out fixed so the SDK never starts when off (#398). Pro: the only signal about real use after launch. Con: one third-party SDK and an App Privacy declaration. | |
| Free cap UX in onboarding | Block the 13th selection with an inline explanation and a "See Pro" link; Continue is never blocked (#401). Pro: honest, with no dead end. Con: changes current ContactCapGate behavior. | |
| Onboarding last-connected step | Keep it (#401, O3). Pro: honest first due dates. Con: one more screen; it's the first cut if onboarding still feels long. | |
| Duo / regular-width split (#379, #368, #378) | Post-launch, plus a 30-minute smoke check (#372) once a Duo runtime exists. Pro: system navigation makes regular width plain, not broken. Con: the open Duo screen looks plain at launch. | |
| App icon (#389) | Ship the Icon Composer version only if the existing art splits into layers in one sitting; otherwise 1.0.1. Pro: the icon is the first impression. Con: needs Brad's art time. | |
| TestFlight round before submission | One internal TestFlight build on Brad's own iPhone for 2 to 3 days, with no external beta round. Pro: catches device-only issues (notifications, background refresh, the real purchase sheet). Con: a few days' delay. | |

## Detailed Plan

Context for a fresh session: repo `slavins-co/keep-in-touch`, local checkout `~/Developer/slavins-co/keep-in-touch`. Audit artifacts (local scratch, may be gone): synthesis, critics, screenshots. Durable record: the issues below and their comments, and each PR body. The tier labels are `launch-blocker`, `pre-launch` and `post-launch`. Polish PRs stack on `feature/366-xcode-27-2` (PR #393); rebase that branch on `main` after the main-based blockers merge.

### Phase 1 - Platform and launch-blockers (code)
- [x] U1 Xcode 27.2 platform (#366): PR #393, ready, reviews done
- [x] Privacy manifest UserDefaults (#371): PR #392, ready, reviews done
- [x] B1 Contacts sync safety (#397): PR #413, ready
- [x] B2 Onboarding re-import + denied button (#396): PR #412, ready
- [x] B3 Never-contacted truth + staggered first due dates (#395): PR #415, ready (stacked on #412)
- [x] B4 Analytics opt-out (#398): PR #411, ready
- [x] B5 Store compliance + Beta flag (#394, #400, #381): PR #417, ready
- [x] B6 Support row, privacy policy, Settings Restore row removal (#399): PR #414, ready

### Phase 2 - Design and polish (code, stacked on feature/366)
80% set, in order (shipping-editor ruling, trims recorded in each issue):
- [x] C1 + I1 foundations (#404, #403): PR #416, ready (dark-mode button label contrast is an open call)
- [x] O1 Onboarding shell, picker, limited access, cap (#401): PR #420, merged
- [x] O2 + O3 Onboarding screens, lists, signature moment (#401): PR #423, merged
- [x] O4 Tour pile-up removal (#402): PR #418, merged
- [x] H1 Home shell (#382, #34): PR #421, merged
- [x] H2 Home rows and states (#405): PR #424, merged
- [x] D1 Person detail as a system sheet (#406): PR #419, merged
- [x] D2 Person detail content (#407): PR #426, merged
- [x] PW Paywall (#410): PR #422, merged
- [x] I2 App icon (#389): moved into the redesign (P35, its PR-28); shipped in #510 (`ae362f2`). #389 closes after Brad's device check.
Remaining 20%, correctness first:
- [x] PL-A + S2 Notification correctness (#370, #409): PR #425, merged
- [x] D3 Log sheet + bulk (#369): PR #429, merged
- [x] S1 Settings structure (#408): PR #427, ready
- [x] PL-B Intents auth + grammar (#384) and widget truth (#395 follow-up): PR #428, ready
- [ ] Duo 30-minute smoke check (#372) once a Duo runtime is installed; fix only what clips or letterboxes

### Phase 2.5 - Bespoke redesign (code; blocks phase 3)
- [x] Run `tasks/plans/2026-12-15-redesign-implementation.md`: the audit PR, then 37 issues in 28 PRs (fixes and platform, foundation, components, screens, motion and the icon). Claude merges under Brad's grant; Brad device-checks after merges. (Done 2026-12-17: all 28 PRs plus the Welcome title #512 merged; last `ae362f2`.)
- [x] Its stage G closes this phase: every screen reviewed in light, dark and AX 5, and the device-check follow-ups closed. (2026-12-17: screens reviewed; the device checks are listed for Brad in the redesign plan's Stage G and become issues from his feedback; AX 5 fixes in #513.)

### Phase 3 - Release path (Brad)
- [x] Merge PRs in the order on the morning review page; CI green on each (`Build & Unit Test`)
- [ ] #350 Cloudflare forwarding for the support address (needed by #399's Contact Support row)
- [ ] Support URL page and Privacy Policy URL live (GitHub Pages), dated
- [ ] App Store Connect: Paid Apps agreement, tax and banking, IAP product ready and attached to the version (#376 comment has the verified list)
- [ ] App Privacy answers, age rating, Review Notes text (drafted in #376)
- [ ] Description, subtitle, keywords (#66; draft in #376)
- [ ] Screenshots, iPhone only, captured with Demo Mode after the polish PRs land (#65)
- [ ] Bump MARKETING_VERSION to 1.0.0 and CURRENT_PROJECT_VERSION, tag, archive (Release for App Store; Beta for TestFlight per #394)
- [ ] Internal TestFlight build on Brad's iPhone, 2 to 3 days. Guards against: device-only failures in notifications, background refresh and the real StoreKit sheet, which the simulator can't show. Skipping it means review or first users find them.
- [ ] Submit for review (#68 checklist); answer export compliance
- [ ] Live: confirm the listing, purchase and restore on a real device

#### Age-assurance items (added 2026-12-26)
**Do all of these before the "Submit for review" box above, and the first one before the archive box.** Detail, sources and the release checklist: `tasks/plans/2026-12-26-regulatory-compliance.md`.
- [x] #554, #555 (privacy policy) and #556 (privacy manifest) merged (#606)
- [ ] **Turn on Declared Age Range for `slavins.co.KeepInTouch` in the Apple developer account, before the next TestFlight or App Store build.** It is off as of 2026-12-28: the device build for #612 failed on it, and the copy tested on the phone left that permission out. So the age check has still never run on a device. Done when a device build signs with `com.apple.developer.declared-age-range` still in `StayInTouch.entitlements`
- [ ] Age rating answers, including Age Assurance (the record replaces the "No" in the #376 draft; Review Notes updated to match), Shared Location and Dating; rationale saved
- [ ] Privacy label lists Device ID and Product Interaction
- [ ] EU trader status declared; availability set to the US only
- [ ] Sandbox age scenarios tested on a device with iOS 27.3 or later (27.4 for Texas once available)

### After launch
Post-launch backlog is the `post-launch` label, led by P1s: #379/#368/#378 regular width and Duo, the notification 64-request cap and reset-path safety (in the synthesis post-launch list; file when picked up), widgets privacy (#387), #383 iOS 18 target, #367 CI on Xcode 27.

### Deviations and notes
- The audit ran on Xcode 27.2, not the 27.1 the October issues name.
- Duo and regular-width visual QA could not run (no compatible Duo runtime; the iPad simulator needed an approval no one was there to give).
- PR screenshots were checked on the review-station simulator with Apple's sample contacts, not attached.

- Review page (morning decisions): https://claude.ai/artifact/9HqYbDsZf5VX4uVKj1y6tk
- A local integration rehearsal merged all 21 branches: builds, 892 tests pass; 6 merges conflict on GitHub (#415, #420, #423, #426, #421, #427).
