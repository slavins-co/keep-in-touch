---
type: plan
created: 2026-12-14
status: draft
owner: Brad
runbook: ~/.claude/skills/ios-design-pass (audit mode, extended from polish to redesign)
prompt: vault _System/Prompts/2026-12-14-KIT-Bespoke-Design-Audit-Session-Prompt.md
---

# KIT bespoke design audit

## Summary

Keep In Touch works and is well built, but it reads as stock SwiftUI parts combined with care. This audit takes it to an app with a point of view (type, iconography, layout, onboarding, motion, app icon) without changing what it does. It ships before 1.0: the remaining launch work in `tasks/plans/2026-12-14-App-Store-Launch-Plan.md` waits for it (Brad, 2026-12-14, settled).

It runs in two review rounds, so Brad picks a direction before judging details:
- **Round 1 (direction):** deployment target, the core-function invariants, and 2-3 identity directions plus "keep current, polish only", each rendered as real SwiftUI (Home, person detail, onboarding screen 1, light and dark). One review page, then stop.
- **Round 2 (proposals):** baseline renders of every screen and state, a stock-parts inventory, blind critique lenses plus `adversarial-ios-design` once, and numbered proposals with before and after renders. One review page, then stop.
- **After Brad's decisions:** issues filed in order (foundation, components, screens, motion, app icon), the launch plan updated, and the audit PR at the merge gate after `/code-review` and `/security-review`.

Nothing outside `DesignLab` prototypes changes screens in this session unless Brad says so.

**Token budget (stated up front):** about 4M tokens for the whole audit. Round 1 about 1.2M (this session plus two research agents). Round 2 about 2.8M: baseline previews and renders about 0.8M, five blind lenses across three areas about 0.9M, `adversarial-ios-design` once about 0.4M, proposals and the review page about 0.7M. Actual use is reported at each stop.

## Decisions

| Decision | Claude's recommendation (main pro / main con) | Brad's change |
|---|---|---|
| **Round 1** | | |
| R1.1 Deployment target (17, 18, 26 or 27) | Filled at the Round 1 stop. | |
| R1.2 Core-function invariants | The numbered list in `design/audits/2026-12-14-invariants.md`. Brad confirms or edits it; later proposals flag any invariant they touch. | |
| R1.3 Identity direction | Filled at the Round 1 stop. | |
| **Process (clear defaults)** | | |
| P1 Branches | `feature/design-audit` holds the plan, spec docs, previews, inventory, contact sheets and prototype renders, and becomes the audit PR. `design-lab` (from it) holds the `DesignLab` prototype code under `#if DEBUG` and never merges. Pro: renders are committed without shipping prototype code. Con: switching branches in the open Xcode project. | |
| P2 Xcode bridge | Registered at local scope for this folder (Brad's yes, 2026-12-14). This session started before it, so calls go to `xcrun mcpbridge` over stdio from a scratch client, as the Inbound pilot did. | |
| P3 Fixtures | Apple's simulator sample contacts (Kate Bell, Daniel Higgins Jr., John Appleseed, Anna Haro, Hank M. Zakroff, David Taylor) plus one deliberately long fixture name. No invented "real-looking" people. | |
| P4 Type in prototypes | System designs (SF Pro widths, New York serif, SF Rounded), so prototypes follow Dynamic Type and Bold Text for free and nothing is downloaded. An OFL face can replace one in Round 2 if Brad wants more character. | |

## Detailed Plan

Context for a fresh session: repo `slavins-co/keep-in-touch`, main checkout `~/Developer/slavins-co/keep-in-touch` (never a worktree, because Xcode renders from it). `origin/main` at `bd4f80d` when this started (two commits past the prompt's `e2eebdb`: #432, #433); the audit branch is rebased on it. Runbook: `~/.claude/skills/ios-design-pass/SKILL.md` and its `references/`. House style: `~/.claude/rules/design.md`. Precedence: Brad's words, house style, this repo's `design/DESIGN.md`, then any skill. Research: Homelab `reports/iOS app design toolkit for Claude.md`. Worked example: `~/Developer/slavins-co/package-tracker/design/`.

### Phase 0: Preflight
- [x] Read the session prompt, runbook (SKILL, setup, audit), research Decisions, pilot results and addendum, Inbound `DESIGN.md`.
- [x] Repo clean on `main`, no open PRs. Worktrees under `.claude/worktrees` (5) hold no visual-review files; left untouched. `brag-output/` left alone.
- [x] Branch `feature/design-audit` created before the first edit; identity checked (`slavins-co`).

### Phase 1: Tools
- [x] Xcode bridge registered (local scope) and `XcodeOpenWorkspace` returns KIT's workspace; `RenderPreview` returns a PNG at `snapshot.path` (first render 16 s).
- [ ] Copy `swiftui-expert-skill` and `compose-app-icon` from package-tracker `.claude/skills/` with their LICENSE and NOTICE files.

### Round 1: direction
- [ ] R1.1 Deployment target table: Apple's published share (dated), what each target unlocks (verified symbols), fallback code it deletes. Recommend one.
- [ ] R1.2 Invariants list from the code and `FINAL-PRD.md`, saved as `design/audits/2026-12-14-invariants.md`.
- [ ] R1.3 `design-lab` branch with `StayInTouch/StayInTouch/DesignLab/` (DEBUG only): fixtures, today's screens hosted with fixture data, one file per direction with previews for Home, person detail and onboarding screen 1.
- [ ] Render each direction light and dark with `RenderPreview`; commit the renders (not the code) to `feature/design-audit` under `docs/screens/2026-12-14-design-audit/round1/`.
- [ ] Round 1 review page (private artifact) and one message; stop for Brad.

### Round 2: proposals (after Brad picks a direction)
- [ ] Write `design/DESIGN.md`, `design/motion.md`, `design/references/README.md` from the runbook templates for the chosen direction; add the Design section to `CLAUDE.md`.
- [ ] Inventory every screen and state (`design/audits/<date>-inventory.md`), including widgets, App Intents snippets, tips, sheets, alerts, paywall, Settings.
- [ ] `#Preview` per state under `#if DEBUG` with worst-case fixtures; render matrix per `references/audit.md`; contact sheets in `docs/screens/<date>-design-audit/`.
- [ ] Record key flows per `motion.md` rule 12 (log a touch, open a person, onboarding), with a mid-transition tap and a Reduce Motion pass.
- [ ] Stock-parts inventory with a verdict per part: keep stock (why), restyle with tokens, replace, or remove.
- [ ] Blind critique: five lenses per area (Home and logging; person detail and settings; onboarding, paywall and system surfaces). Then `adversarial-ios-design` once, with the house-style overrides pinned.
- [ ] Proposals, numbered and grouped (foundation; screens; widgets and system surfaces; notification wording; iconography and app icon; motion), each with problem and evidence, before and after renders, why, size, invariant risk, dependencies and an implementation spec.
- [ ] Round 2 review page with Accept / Reject / Steer and notes, sorted close calls first; decisions mirrored into this table; stop for Brad.

### After Round 2
- [ ] File accepted and steered proposals as issues in order: foundation, components, screens, motion and the signature moment, app icon. Each implementable via `/implement`, with before and after renders and rule-12 recordings for motion.
- [ ] Update the launch plan: the redesign is its first phase; #65 (screenshots) and #389 (icon) depend on it.
- [ ] Audit PR: spec docs, previews, inventory, contact sheets, prototype renders. Full test suite green on every commit. `/code-review` and `/security-review` run; stop at the merge gate.
- [ ] New gotchas added to the `ios-design-pass` skill files.
