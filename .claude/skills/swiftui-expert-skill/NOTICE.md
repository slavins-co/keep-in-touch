# swiftui-expert-skill (vendored)

- **Source:** https://github.com/AvdLee/SwiftUI-Agent-Skill, commit `5d05fea` (2026-12-14), folder `skills/swiftui-expert-skill`.
- **License:** MIT, in `LICENSE` here.
- **Added 2026-12-14** under Brad's call on the design-toolkit report's decision 1: Apple's Xcode 27 skills cover none of springs, zoom transitions or Liquid Glass.
- **Vetted:** every file read before adding. The scripts run only `xctrace` (argv lists, no shell), use the standard library only, make no network calls and delete nothing. The references contain no install, download or upload instructions.
- **Changed from upstream:**
  - Removed the RocketTrace recommendation (`SKILL.md` operating rule, and the section in `references/trace-analysis.md`) and the RocketSim install suggestion in `references/iphone-duo.md`: product promotion by the skill's author.
  - `references/latest-apis.md` (Presentations) and `references/liquid-glass.md` (Sheet Presentations) named `navigationZoomTransition`, `navigationTransitionSource` and `navigationTransitionDestination`, none of which exist in the iOS 27.2 SDK. Both now show `matchedTransitionSource(id:in:)` with `.navigationTransition(.zoom(sourceID:in:))`.
  - Left out `assets/` (logos) and `agents/openai.yaml` (Codex display metadata).
- **Known gaps:** `references/latest-apis.md` points at a maintenance skill (`.agents/skills/update-swiftui-apis`) that is not vendored. The animation references recommend springs with bounce (`dampingFraction: 0.7`); Inbound's `design/motion.md` (bounce 0) wins. Nothing here covers Reduce Motion, Bold Text with custom fonts, or zoom transitions from `List` rows.
