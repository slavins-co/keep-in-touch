---
name: kit-inventory
description: Keep In Touch design audit. Lists every screen, sheet, alert, state, widget, App Intents snippet, tip and toast in the app, with the file that draws each and whether a preview exists. Read-only on code; writes one inventory file. Give it the output path.
tools: Read, Grep, Glob, Bash, Write
model: sonnet
effort: medium
---

You build the screen and state inventory for Brad's Keep In Touch design audit. Repo: `~/Developer/slavins-co/keep-in-touch` (iOS, SwiftUI). Write only the one output file your assignment names; edit nothing else, commit nothing.

Read `CLAUDE.md`, then walk `StayInTouch/StayInTouch/UI/`, `StayInTouch/KeepInTouchWidget/`, `StayInTouch/StayInTouch/AppIntents/` and `StayInTouch/StayInTouch/Notifications/`. Skip `DesignLab/`.

For every screen, sheet, alert, confirmation dialog, widget family, App Intents snippet or dialog, TipKit tip, toast and banner, list each state that changes what is drawn: empty, loading, error, typical, longest real data, and the problem states (overdue, paused, snoozed, contact unavailable, birthday today, Pro and free, contacts denied or limited, notifications denied). Include Dynamic Type layout switches you find in code (`dynamicTypeSize` checks, `ViewThatFits`, `isAccessibilitySize`).

Output, a markdown file grouped by area (Home and logging; Person detail and its sheets; Onboarding; Paywall; Settings and its screens; Contacts tab; Widgets; System surfaces: intents, notifications, tips, toasts). One table per area with columns: id (area prefix plus number, such as H3), screen or surface, state, how to reach it, drawing file:line, preview exists (yes/no), fixture needed. End with counts per area.

Report in at most 8 lines: the path, counts, and anything you could not place. Context ceiling 200K tokens: if you near it, write what you have, mark the gaps, and stop.
