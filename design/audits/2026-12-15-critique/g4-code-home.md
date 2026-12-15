# g4 code lens 5: API correctness, Home and logging (H)

Scope: files cited by inventory section H plus direct subviews under `StayInTouch/StayInTouch/UI/` (paths below are relative to `StayInTouch/StayInTouch/`). Skills read: swiftui-specialist (soft-deprecated list), swiftui-pro, swiftui-whats-new-27. SDK names checked in the 27.2 swiftinterface: `safeAreaBar` (iOS 26), `ToolbarSpacer`, `searchToolbarBehavior`, `scrollEdgeEffectStyle`, `ButtonRole.close` (all iOS 26), `Tab(_:image:value:content:)` (iOS 18). `TipKit`, `PrivacyOverlayManager` and the `@MainActor` toast managers have no strict-concurrency problems.

## Findings

| finding | file:line | rule or source | fix | size | class |
|---|---|---|---|---|---|
| Toast slide-in/out uses a fixed `.easeInOut(0.3)` with no Reduce Motion path. The success toast is on every log. | UI/Views/Shared/SuccessToast.swift:85 | CLAUDE.md "respect reduced motion"; UI/Motion.swift `.motion(value:)`; swiftui-pro accessibility.md | Replace with `.motion(value: manager.current?.id)`. Reduce Motion gives opacity only. | S | Bug |
| Error toast `.animation` sits on the view inside `if let`. A view being removed no longer carries its modifier, so the exit is not animated. The animation also has no Reduce Motion path. | Utilities/Views/ErrorToast.swift:76 | swiftui-pro views.md (animation placement); UI/Motion.swift | Move `.motion(value: manager.currentError?.id)` to the outer `content.overlay(...)` chain, as SuccessToast does. | S | Bug |
| Error toast dismiss is an icon-only `xmark` button with no accessibility label. VoiceOver reads "xmark". | Utilities/Views/ErrorToast.swift:63-68 | CLAUDE.md Accessibility: every interactive element has a label | Add `.accessibilityLabel("Dismiss")`. | S | Bug |
| Neither toast tells VoiceOver anything when it appears. They are overlays that vanish in 5 s, so "Logged a connection with X" and "Couldn't save" are never heard. SuccessToast lengthens the timer for VoiceOver but never posts an announcement. | UI/Views/Shared/SuccessToast.swift:40-57; Utilities/Views/ErrorToast.swift:17-24 | swiftui-pro accessibility.md; repo already uses `AccessibilityNotification` in PersonDetailView | In `show(_:)` post `AccessibilityNotification.Announcement(message).post()`. | S | Bug |
| Select-mode bar animates with a fixed `.easeInOut(0.25)`. No Reduce Motion path, and the code spec says 0.25-0.4 s springs. | UI/Views/MainTabView.swift:70 | CLAUDE.md reduced motion; UI/Motion.swift | `.motion(value: selectionCoordinator.isSelectMode)`. | S | Bug |
| Onboarding/walkthrough swap animates with a fixed `.easeInOut(0.3)` on `tutorialCompleted`. | UI/Views/ContentView.swift:32 | same | `.motion(value: tutorialCompleted)`. | S | Bug |
| Section-index scroll uses `withAnimation(.easeInOut(0.3))` with no Reduce Motion path. | UI/Views/Settings/NewContactsPickerView.swift:71 | same | Use `MotionPolicy.withMotion(reduceMotion:)`, which needs `@Environment(\.accessibilityReduceMotion)`. | S | Bug |
| `colorScheme` conditional in a view. `ContactCard` reads `@Environment(\.colorScheme)` only to pick 16 vs 14 pt of padding. The repo forbids this. The DS helper `contactCardVerticalPadding(scheme:)` and its siblings (`contactCardAvatarSpacing`, `sectionHeaderTracking`) also take a `ColorScheme`. | UI/Views/Home/ContactCard.swift:24,80; UI/DesignSystem.swift:455-467 | CLAUDE.md "no colorScheme conditionals in views" | The redesign can drop the 2 pt light/dark difference. Otherwise make it a token and remove the `colorScheme` read from the view. | S | Bug |
| `FreshStartPromptView` is a bare `VStack` with two `Spacer`s, a 3-row `Label` list and two buttons, and no `ScrollView`. At accessibility sizes the content exceeds the screen and cannot scroll, so "Start Fresh" and "Not Now" can sit off-screen. | UI/Views/Home/FreshStartPromptView.swift:16-57 | swiftui-pro accessibility.md (Dynamic Type); CLAUDE.md Dynamic Type | Wrap in `ScrollView` with `.scrollBounceBehavior(.basedOnSize)`, or put the buttons in `safeAreaBar(edge: .bottom)`. | M | Bug |
| The decorative `arrow.counterclockwise` symbol is not hidden from VoiceOver. The fixed 56 pt `onboardingIcon` is allowed as a decorative glyph. | UI/Views/Home/FreshStartPromptView.swift:19 | swiftui-pro accessibility.md | Add `.accessibilityHidden(true)`. | S | Craft |
| Below xxLarge the row falls back to the `VStack` in `ViewThatFits` with `nameLine` at `lineLimit(1)`. Long names plus a nickname still truncate between default and xxLarge. The header comment says names wrap instead of truncating. | UI/Views/Home/ContactCard.swift:100-110,123 | CLAUDE.md Dynamic Type; one-line cage | Use `lineLimit(2)` in the non-stacked branch. | S | Craft |
| The select-mode subtitle ("Forgot someone?" edit text) is `lineLimit(1)` with tail truncation. At accessibility sizes the text that explains the mode is cut. | UI/Views/Shared/SelectionActionBar.swift:28-29 | one-line text cage | Drop `lineLimit(1)`, or use `lineLimit(1...3)`. | S | Craft |
| The toast action pill is `lineLimit(1)` plus `fixedSize(horizontal: true)`. At large sizes it takes the width and squeezes the message. The dismiss `xmark` has no 44 pt frame. | UI/Views/Shared/SuccessToast.swift:100-120 | CLAUDE.md Dynamic Type; HIG 44 pt | Stack action below message at AX sizes (`ViewThatFits`). Add `.frame(minWidth: 44, minHeight: 44)` and `.contentShape(.rect)` to the dismiss button. | S | Craft |
| Four equal tiles share one `HStack` with `.caption` text at `lineLimit(2)`. At AX3 and above, "FaceTime" and "More connection types" truncate or break mid-word. | UI/Views/PersonDetail/TouchMethodPicker.swift:30-35,94-100 | swiftui-pro accessibility.md; one-line cage | Use `LazyVGrid(columns: [.init(.adaptive(minimum: 80))])`, or `ViewThatFits` falling back to 2 columns. | M | Craft |
| The "Recent" chip is `lineLimit(1)` inside a horizontal `ScrollView`. At large sizes the label ("A, B, C +2") clips. Avatars are a fixed `size: 24`. | UI/Views/Bulk/RecentGroupsSection.swift:62-66,87 | one-line cage; `@ScaledMetric` as used in ContactCard | Drop `lineLimit(1)` and scale the avatar with `@ScaledMetric`. | S | Craft |
| `NewContactsPickerView` hand-rolls a search field (`TextField` plus `.roundedBorder`) above the list. | UI/Views/Settings/NewContactsPickerView.swift:49-52 | swiftui-pro views.md; HomeView already uses `.searchable` | Use `.searchable(text:)` on the `List`. Native placement, clear and cancel, correct VoiceOver. | M | Craft |
| The A-Z index buttons use `.caption2` with a 24x18 frame, below the 44 pt target. The index is a custom side rail inside an `HStack` next to the `List`. | UI/Views/Components/SectionIndexView.swift:21-27; NewContactsPickerView.swift:55-76 | HIG 44 pt | Grow the touch area with `.contentShape(.rect)` and a 44 pt width. | S | Craft |
| `BulkLogTouchModal` copies the Time of Day picker and Notes field (with its own 500 limit) instead of using `TouchTimeAndNotesFields`. Two limits can drift. | UI/Views/Bulk/BulkLogTouchModal.swift:77-87 vs PersonDetail/TouchEditorForm.swift:28-40 | swiftui-pro views.md (reuse) | Replace lines 77-87 with `TouchTimeAndNotesFields(selectedTimeOfDay: $selectedTimeOfDay, notes: $notes)`. | S | Craft |
| `Task.sleep(nanoseconds:)` is the legacy overload. | Utilities/Views/ErrorToast.swift:20 | swiftui-pro swift.md | `try? await Task.sleep(for: .seconds(DS.Timing.errorToastSeconds))`, as SuccessToast does. | S | Craft |
| "Not Now" is a plain-style text button with a font and no frame. Its tap area is the text only. | UI/Views/Home/FreshStartPromptView.swift:48-54 | HIG 44 pt | `.frame(minHeight: 44)` and `.contentShape(.rect)`. | S | Craft |

## iOS 26 floor

Dead `#available` checks:
- UI/Views/MainTabView.swift:143-151. `closeDetailButton` branches on `#available(iOS 26.0, *)`. Once the floor is 26, collapse it to `Button(role: .close) { selectedPerson = nil }` with the existing accessibility label. The `else` branch ("Done") goes. Size S, Craft.
- No other `#available` or `@available` in the H files.

Soft-deprecated API:
- UI/Views/MainTabView.swift:23-53. `tabItem` is soft-deprecated, with `Tab(title:image:value:content:)` as the replacement (swiftui-specialist soft-deprecated-apis.md). Move to `Tab("Home", systemImage: "house", value: 0) { ... }` and the same for Contacts and Settings. The manual filled/outline swap (`selectedTab == 0 ? "house.fill" : "house"`) is then handled by the system. This also gives access to `Tab(role: .search)` if Home search moves to the tab bar. Size M, Craft.

Usable without a gate once the floor is 26 (all confirmed in the 27.2 interface):
- `safeAreaBar(edge:content:)` for `SelectionActionBar` (MainTabView.swift:55-64). It gets the system scroll-edge treatment and replaces the hand-built `ctaContainerBg` plus 1 pt `borderMedium` overlay (SelectionActionBar.swift:63-66). Size M.
- `searchToolbarBehavior(.minimize)` and `ToolbarSpacer` for the Home toolbar (HomeView.swift:36,320-335).
- `scrollEdgeEffectStyle(_:for:)` under the large title.
- `Button(role: .close)` is already used and becomes unconditional.
- `Tab(...)` init (iOS 18) is already available at 17+ checks, so it is not gated by the floor change.

## Checked, no finding

- `onTapGesture`: none in H files. Rows use `Button`, and `.accessibilityHint("Opens contact details")` describes an outcome.
- `GeometryReader`: none.
- Fixed font sizes: only `DS.Typography.onboardingIcon` (decorative, exempt). `sectionHeaderMono` is a text-style-based monospaced font and scales.
- Hints: all reviewed hints ("Opens confirmation before resetting", "Fills selection with this group", "Sets connection type to ...") describe outcomes.
- Strict concurrency: `SuccessToastManager` and `ErrorToastManager` are `@MainActor` and their `Task`s inherit it. `ContactCard`'s `nonisolated static` helpers touch no isolated state. `PrivacyOverlayManager` is `@MainActor` with `@objc` selectors, and its `deinit` touches only a `let`. TipKit `@Parameter static var` is the documented pattern. No issues found.
- The row `.swipeActions` has no `if` inside, matching the lesson in memory.
