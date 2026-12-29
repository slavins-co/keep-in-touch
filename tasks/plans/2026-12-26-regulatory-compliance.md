---
title: Keep In Touch - App-store age-assurance compliance record
status: in-progress
created: 2026-12-26
owner: Brad
---

# App-store age-assurance compliance record

What the app does about the US state age-assurance laws, why, and what has to happen before launch and before later updates. This record is not legal advice.

Each fact is marked **verified** (read at the linked source on 2026-12-26) or **unconfirmed** (secondary source, conflicting sources, or nothing found).

## 1. The laws

| Law | Status and date | What it asks of a developer | Mark and source |
|---|---|---|---|
| California AB 1043, amended by AB 1856 | Operative 2027-01-01. Apps downloaded before then and updated on or after 2026-01-01 must request by 2027-07-01 | Request an age signal when the app is downloaded and launched on a device, use it to comply with applicable law, never prompt the user to change it, do not share it beyond the law's purpose, and do not request it where no law requires it | verified: [AB 1856](https://leginfo.legislature.ca.gov/faces/billTextClient.xhtml?bill_id=202520260AB1856) (the codified pages still show the [2025 text](https://leginfo.legislature.ca.gov/faces/codes_displayText.xhtml?lawCode=CIV&division=3.&title=1.81.9.&part=4.&chapter=&article=)) |
| Texas SB 2420 | In force since 2026-06-04. Appeal (CCIA v. Paxton) pending at the Fifth Circuit | Rate the app and each purchase (121.052), give notice before a significant change (121.053), verify age category and parental consent through the store (121.054), use that data only for the law's purposes and delete it after verification (121.055) | law text verified: [SB 2420](https://capitol.texas.gov/tlodocs/89R/billtext/html/SB02420F.htm); start date: [Apple](https://developer.apple.com/news/?id=sg176nne); no appeal ruling found, unconfirmed: [case page](https://ccianet.org/litigation/ccia-v-paxton-w-d-tex/) |
| Alabama HB 161 | Effective 2027-01-01. Rule-making open | Verify age category and consent through the store at download and purchase, notify stores of significant changes, do not share age data | law text verified: [HB 161](https://alison.legislature.state.al.us/files/pdf/SearchableInstruments/2026RS/HB161-enr.pdf), [rule-making](https://www.alabamaag.gov/alabama-app-store-accountability-act/). That enforcement waits for the rules and that a lawsuit is stayed: unconfirmed |
| Utah SB 142, amended by HB 498 | Developer duties start 2027-05-06 | Verify age category and consent through the store, notify of significant changes, do not share age data, do not enforce terms against a minor without consent | verified: [HB 498](https://le.utah.gov/Session/2026/bills/enrolled/HB0498.pdf) |
| Louisiana HB 977 (replaced HB 570) | Effective 2027-07-01 | Verify age category and consent through the store, notify of significant changes, do not sell age data | verified: [Act 185](https://www.legis.la.gov/legis/ViewDocument.aspx?d=1475238) |
| Colorado SB26-051 | Effective 2028-07-01. Apps downloaded before then and last updated on or after 2027-07-01 must request before 2029-01-01 | Request an age signal at first launch and use it only to comply with law | verified: [session law](https://leg.colorado.gov/laws/session-laws/SB26-051/343/download) |
| Illinois HB 5511 | Request duty by 2028-07-01 | Applies to social platforms. **Not KIT**, which has no profiles, friend lists or posts | verified: [bill status](https://ilga.gov/ftp/legislation/104/BillStatus/HTML/10400HB5511.html) |

## 2. How the app meets them

Delivered by the change for #554; true once that is merged.

- Where a law requires it (Texas today; California from 2027-01-01), the app asks Apple for the user's age range each time it launches, through the [Declared Age Range API](https://developer.apple.com/documentation/declaredagerange). Elsewhere it does not ask. How it decides depends on the iOS version:
  - iOS 26.4 and later: it asks only when Apple says the person is eligible for age features and lists the age range itself as required (`declaredAgeRangeRequired`).
  - iOS 26.2 and 26.3: Apple says only that some age law may apply, so the app asks whenever it does, even if that law covers only app changes.
  - iOS 26.0 and 26.1: Apple cannot say whether a law applies, so the app never asks, even in Texas or California.
- Alabama is a known gap. Apple's [age assurance page](https://developer.apple.com/support/age-assurance/), read 2026-12-26, says: "Alabama HB161 takes effect on January 1, 2027, but rule-making is pending and may impact compliance obligations. As a result, Apple is pausing rollout of its compliance solution at this time." The app asks only where Apple reports a requirement, so while Apple reports none for Alabama it does not ask there and analytics run as they do elsewhere. What Apple's check returns in Alabama: unconfirmed. See question 10.
- The range is held in memory for that launch only. It is never stored, never added to analytics, and never sent to the developer or anyone else.
- Usage analytics (TelemetryDeck, anonymous, on by default with an opt-out in Settings) start only once Apple reports that no age range is required or that the user is 18 or older. From iOS 26.4 that includes a person covered by another age duty, such as the one on app changes: the app does not ask them, and analytics run without an age check. If Apple reports under 18, or the app cannot find out whether a law applies or what the age range is, analytics stay off for that launch. On iOS 26.0 and 26.1 they are therefore always off, everywhere.
- Nothing else changes for anyone.

Parental consent and revocation: the app relies on Apple's store, which gates downloads and purchases for minors and stops the app from launching when consent is revoked (verified: [Apple age assurance](https://developer.apple.com/support/age-assurance/)). The app enforces no terms of its own against anyone.

Apple's coverage, verified at the same [Apple page](https://developer.apple.com/support/age-assurance/):

- California: age categories are shared automatically for Apple Accounts created on or after 2027-01-01, on iOS 27.3 or later.
- Texas: applies to accounts created on or after 2026-06-04. The page states iOS 27.4 for automatic categories, which does not fit Texas being live earlier: unconfirmed.
- Utah and Louisiana: "Coming soon". Alabama: paused.

## 3. App Store Connect and release steps (Brad)

- [ ] Before archiving any build: #554 merged together with its privacy policy (#555) and privacy manifest (#556) changes, and the Declared Age Range capability enabled on the App ID (the app's new entitlement needs it to sign). Before merging, check that the policy's "Age and children" section matches section 2 here: analytics also run, with no age check, for someone an age law covers when Apple does not list the age range as required
- [ ] Age rating questionnaire, including "Age Assurance: yes, Declared Age Range API" ([definitions](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/), verified). This replaces the "No" for Age Assurance in the #376 draft. Apple's definition names the API but describes confirming age for access to "specific content or services", and this app only holds analytics, so "yes" is a judgment to confirm. If it stays "yes", say in the Review Notes where the check happens and that no feature is locked by age
- [ ] In the same questionnaire, declare Shared Location: No, and Dating: No. Due for all apps by 2027-01-12 ([Apple](https://developer.apple.com/news/?id=yxkh08us), verified)
- [ ] Save a written age-rating rationale for the app and for the Pro purchase (Texas 121.052). Draft to confirm:
  - App: rated 4+ on the App Store, Texas category under 13 and up. A private reminder list of the user's own contacts. No content shared between users, no in-app messaging, no web browsing, no ads, no location sharing, no dating features, no mature content.
  - Pro purchase: same rating. A one-time unlock of more tracked people and extra organizing tools. It adds no content and nothing in the list above.
- [ ] Privacy label: Device ID and Product Interaction, not linked, not tracking, Analytics ([TelemetryDeck guide](https://telemetrydeck.com/docs/articles/apple-app-privacy/), verified). Purchase History is still open in #376
- [ ] Declare EU trader status. Apple asks for the declaration even when the app is not sold in the EU ([Apple](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/), verified)
- [ ] Availability: United States storefront only at launch
- [ ] Device test on iOS 27.3 or later, and on 27.4 once available (the version Apple lists for Texas), with the [sandbox age scenarios](https://developer.apple.com/documentation/storekit/testing-age-assurance-in-sandbox): under 13, 13-15, 16-17, adult

## 4. Significant-change release checklist

Texas 121.053 is the strictest rule, so use it for every release after 1.0. Ask whether the update:

- [ ] changes the data collected, stored or shared (analytics changes count)
- [ ] adds purchases or ads
- [ ] changes the age rating or the reasons for it
- [ ] materially changes functionality or user experience

A change to the terms or privacy policy of this kind counts too. If any answer is yes, the PermissionKit significant-change flow (#558) must exist and run before the update ships. The first release is not a change.

## 5. Re-check dates

| When | What |
|---|---|
| Before every submission | [Apple's age assurance page](https://developer.apple.com/support/age-assurance/) |
| 2027-01-01 | California and Alabama take effect; check whether Apple has resumed Alabama |
| 2027-01-12 | Age rating declarations due |
| Any day | Fifth Circuit ruling in CCIA v. Paxton |
| 2027-05-06 | Utah developer duties start |
| 2027-07-01 | California request for earlier installs; Louisiana starts |
| While Alabama rule-making is open, and after rules are adopted | Alabama rules |
| 2028-07-01 | Colorado starts |
| Before 2029-01-01 | Colorado request for earlier installs |

## 6. Open questions for a lawyer

1. California's text does not say whether the request is due at first launch or every launch, or how it applies to devices outside California. Is asking at each launch, only where Apple reports a requirement, correct?
2. Accounts created before 2027, and devices below iOS 27.3, may return no California signal. Texas has the same gap for accounts created before 2026-06-04 and, by Apple's page, devices below iOS 27.4. Is making the request enough? On iOS 26.0 and 26.1 the app makes no request at all. Is keeping analytics off there enough, or should the minimum be iOS 26.2?
3. Texas 121.054 asks the developer to verify parental consent. Is relying on the store enough for an app with no server and no per-download consent flag?
4. Alabama (from 2027-01-01), Utah and Louisiana limit re-verification to once every 12 months in some cases. Does a repeat request answered from the operating system's cache count?
5. Do TestFlight installs count as earlier downloads under California 1798.502(b)?
6. Does Colorado's carve-out for apps that do not process personal data reach on-device-only processing? Assumed not.
7. Is the per-installation analytics ID personal data under state law? The vendor says it is not.
8. New York's Child Data Protection Act ([GBL 899-ee](https://newyork.public.law/laws/n.y._general_business_law_section_899-ee), [899-ii](https://newyork.public.law/laws/n.y._general_business_law_section_899-ii)) applies to users known or signaled to be minors. The app does not ask in New York. Is that sufficient?
9. Texas 121.055(b) requires deleting the age data once verification is complete. The app keeps the resulting age bracket in memory until iOS ends the app, which can be days after the check. Is that acceptable, or should it be dropped as soon as the analytics decision is made?
10. Alabama's developer duties start on 2027-01-01, while Apple's Alabama rollout is paused. Is relying on Apple's check enough until it resumes, or must the app do something else there, such as hold analytics?
