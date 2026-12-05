# App Store listing for 2.0

Written 2026-12-02, the day build `2.0 (1)` was uploaded, as a proposal.
**The copy was accepted and written to the 2.0 version record on 2026-12-03**;
the assets were not, and are still 1.3's. See "What is on the record now".
Nothing has been submitted for review. Requirements below were read from Apple's own pages
on the day ([asset best practices](https://developer.apple.com/app-store/asset-best-practices/),
[screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications),
[app preview specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications))
rather than from memory, because the required iPhone size has changed since 1.3
went out.

## The one thing that matters most

**The 2.0 version record carries 1.3's metadata and assets.** So the product
page for 2.0 is, right now, the product page for 1.3:

| Asset set on the 2.0 record | Images | Captured on | Dated in the file name |
|---|---|---|---|
| `APP_IPHONE_67` | 4 | iPhone 16 Pro Max 6.9-inch | no |
| `APP_IPHONE_65` | 4 | iPhone 14 Pro 6.1-inch | no |
| `APP_IPAD_PRO_3GEN_129` | 4 | iPad Pro 12.9-inch (3rd generation) | no |
| `APP_WATCH_ULTRA` | 4 | Apple Watch Ultra 2 49mm, via RocketSim | **2024-09-21** |
| `APP_IPHONE_55` | 4 | iPhone 8 Plus | **2022-06-27** |
| `APP_IPAD_PRO_129` | 4 | iPad Pro 12.9-inch (5th generation) | **2022-06-27** |
| App previews: `IPHONE_65`, `IPHONE_67`, `IPAD_PRO_3GEN_129` | 1 video each | — | — |

The two oldest sets are the 2022 launch screenshots, carried along since 1.0 on
display sizes Apple no longer asks for, and they are the two the **public**
lookup API happens to serve — which is how a session reading the live listing
on 2026-12-05 concluded that every asset was from 2022. Three of the sets carry
no date at all; `APP_IPHONE_67` cannot predate September 2024 because the
device in its name did not exist before then, and the other two are named to
the same pattern, so they are most likely the same batch.

None of that changes the conclusion, and the dates are worth having only so
that nobody re-derives them from the wrong source. **Not one asset was made
later than 2024**, and the courtyard, the complication, the reminders and the
introduction were all written in November 2026, so none of them appears
anywhere on the page. The "What's New" field read *"Small bug fixes. Primarily
that it didn't properly save and load data when both Watch and iPhone apps were
open at the same time."* — which is still exactly what the 1.3 record stores.
The line Apple prepends on the live page about preparing the app for watchOS 27
is the storefront's, not an edit to the record.

That is a **guideline 2.3 (Accurate Metadata)** problem, not a polish problem.
Shipping 2.0 with 1.3's screenshots means the product page does not depict the
app being submitted.

The copy half of that is fixed. **The assets are not**, and they are the half
that cannot be fixed from here: every table row above is still showing 2022 or
2024.

## What is on the record now

Written to the 2.0 record on 2026-12-03 and read back from the server, not
taken from the uploader's reply. **Re-read it with `scripts/asc-record.mjs`
rather than trusting this table** — it needs an App Store Connect API key and
the issuer ID, and its header says where both come from. Every row below was
re-checked that way on 2026-12-05 and still held.

The record was created at `2026-12-02T08:11:28-08:00` and build `2.0 (1)`
landed at `08:57:11-08:00`, so the record came **first**, by forty-six minutes.
This document used to say App Store Connect created the record from the upload;
it did not, and what actually created it is not recorded anywhere. The
consequence is the same either way, since the metadata was inherited from 1.3.

| Field | Where it lives | State |
|---|---|---|
| Subtitle | `appInfoLocalizations/b5e6ba6e` (the editable `appInfo`) | **Written** — `A break without the cigarette` |
| Keywords | `appStoreVersionLocalizations/01744dab` | **Written** — 94 characters |
| Promotional text | same | **Written** — 143 characters, was empty |
| Description | same | **Written** — 6 paragraphs, 1068 characters |
| What's New | same | **Written** — 638 characters |
| Screenshots, 6 sets | same | **Still 1.3's** |
| App previews, 3 sets | same | **Still 1.3's** |
| Build `2.0 (1)` | the version record | **Not attached** — the build is `VALID` and waiting |

Two things learned in the writing. **App Store Connect renders these fields as
plain text**, so the `**bold**` lead-ins drafted below were stripped rather than
submitted — asterisks would have shown as asterisks. And the subtitle lives on
the `appInfo`, not on the version, so it is shared by every version and the
editable copy is the one in `PREPARE_FOR_SUBMISSION`; the `READY_FOR_SALE` one
still carries 1.3's, which is `Smarter cigarette quitter`. The public lookup
API does not return the subtitle at all, so the live one can only be read from
App Store Connect — do not conclude from `itunes.apple.com/lookup` that there
isn't one.

**The build raises the floor.** `2.0 (1)` reports `minOsVersion 17.0`, where
every 1.x build reported 16.0. Shipping 2.0 therefore drops the iOS 16 devices
the current product page still promises, which belongs in the release notes.
The build also reports `usesNonExemptEncryption: false`, so export compliance
is answered and uploads stop asking.

Nothing here changed what is on sale. 1.3 is untouched.

## What Apple requires

Screenshots: **at least one** per required size, up to **10**, `.png`/`.jpg`,
**no alpha channel or transparency**. Provide the largest required size and App
Store Connect scales down; or upload each size yourself.

| Size | Pixels (portrait) | Required for NSSB? |
|---|---|---|
| iPhone, Dynamic Island **medium** | 1179 × 2556 or **1206 × 2622** | **Yes** — this is the required iPhone size |
| iPhone, Dynamic Island large | 1260 × 2736, 1290 × 2796, 1320 × 2868 | Optional, scales down to medium |
| iPad **13"** | **2064 × 2752** or 2048 × 2732 | **Yes** — see "iPad" below |
| Apple Watch | 416 × 496 (Series 10–12), 422 × 514 (Ultra 3–4), 368 × 448 (SE 3) | **Yes** — required for any app with a watch app |
| iPhone Duo | 1398 × 2034 outer, 2007 × 2853 inner | Not yet — **required from April 2027** for any app built against the iOS 27.1 SDK or later, which this is |

App previews: optional, up to **3** per size and language, **15–30 seconds**,
≤ 500 MB, H.264, ≤ 30 fps, portrait accepted resolution **886 × 1920** for every
iPhone size. Poster frame defaults to the 5-second mark. Processing takes up to
24 hours. Apple's instructions call for capture from a **real device**, not the
Simulator.

Two best-practice rules worth repeating because they bite: **no pricing,
discounts, URLs or copyright symbols** in assets, and assets must suit a **4+
audience** regardless of the app's own rating.

## Copy

### Subtitle — 30 characters

Was `Smarter cigarette quitter`. It described a quitting aid; the app is a
break you take instead. Three drafts, all within the limit:

1. `Take the break, skip the smoke` (30)
2. **`A break without the cigarette` (29) — chosen and written**
3. `Five minutes out, no cigarette` (30)

Two won it. It reads as what the app is rather than what it is against, and it
puts `cigarette` back into the search index — 1.3's keywords carried that word
and the keyword draft below drops it, so without the subtitle it would have
gone missing. One repeats `smoke`, which the app's own name already indexes.

### Keywords — 100 characters

Current: `Stop, quit, smoking, cigarettes, mindfulness, healthy` — 53 characters
used, and three of the six words (`smoking`, `cigarettes`, and effectively
`stop`) are already indexed from the app's name, so they are spent twice.

Draft, 94 characters, no word repeated from the name or subtitle:

```
quit,nicotine,cravings,vape,tobacco,habit,tracker,timer,streak,mindful,pause,outside,coworkers
```

### Promotional text — 170 characters, editable without a new version

Was empty, which wasted the one field that can be changed any time without
shipping a build. Written (143):

> New in 2.0: the courtyard. See who else is out on a break right now, ask for a
> light, or wait for company — anonymously, no accounts, no names.

### What's New in 2.0

> You don't have to take the break alone any more.
>
> **The courtyard.** Step outside and see who else is out on a break right now —
> anonymously, with no names and no accounts. Ask for a light, give one to a
> stranger, or wait a moment and see if anyone turns up.
>
> **On the watch.** A complication on your watch face shows today's breaks and
> counts down while a break is running. Phone and watch keep each other up to
> date, so a break you start on one shows up on the other.
>
> **Reminders.** The app can nudge you at random times, if you'd rather not have
> to remember.
>
> And a short introduction the first time you open it, so the courtyard isn't a
> mystery.

### Description

The existing description is good and should mostly stay — it has a voice, and
the voice is the product. It is missing the courtyard and has never mentioned
the watch at all. Proposed: keep the first two paragraphs and the sign-off
verbatim, and add two paragraphs in the middle.

> Breaks are healthy, but smoking is bad, so why not have breaks without smoking?
>
> Non-Smoking Smoke Breaks let you keep the best of what you do today. Relax, go
> outside, empty a coffee machine, breathe the air, and consider life choices
> without stressing your capillaries or mortifying innocent bystanders.
>
> **Nobody smokes alone, so nobody breaks alone either.** Step into the courtyard
> and see who else is out right now. Ask for a light, give one to a stranger, or
> wait a moment for company. No names, no accounts, nothing to sign up for —
> just the small company of people doing the same thing at the same time.
>
> **It's on your wrist too.** Start a break from the watch, watch the cigarette
> burn down on your watch face, and let the phone and the watch keep each other
> up to date.
>
> Set reminders or be spontaneous and if you enter how much a pack of 20 costs,
> this app will even keep you updated on how much you haven't spent on
> cigarettes today, as a daily average, or of all time.
>
> Non-scientifically proven to have no impact on surgeon generals. May cause
> health benefits.

## Screenshots: six, in this order

Up to three show in search results, so the first three carry the weight. Lead
with the core experience, then the new thing, then the payoff.

| # | Screen | Overlay caption |
|---|---|---|
| 1 | The cigarette lit, burning down, named | **Five minutes. No cigarette.** |
| 2 | The courtyard with a few strangers out | **See who else stepped outside.** |
| 3 | "got a light?" asked and answered | **Ask for a light. Anonymously.** |
| 4 | Breaks today / average / all time, money saved | **The breaks, and the money you didn't spend.** |
| 5 | Watch face with the complication counting down | **On your wrist, counting down.** |
| 6 | The cigarette designer | **Roll your own.** |

Keep captions to one short line each, in the app's own typeface, in the top
safe area, and localise them if the listing is ever localised.

### Captured so far

`appstore-assets/iphone-6.3/` holds two real captures from an iPhone 18 Pro
simulator at **1206 × 2622**, the exact required size: the cigarette unlit and
the cigarette lit as "Olive Terrace". They are marked `RAW` because they are not
submittable yet — see below.

### Three things to fix before any capture is submittable

None of this is affected by the copy having been written: the assets on the
record are untouched, and replacing them still needs these three fixed first.

1. **The status bar.** `xcrun simctl status_bar <udid> override --time "09:41"
   --batteryState charged --batteryLevel 100 --wifiMode active --wifiBars 3
   --cellularMode active --cellularBars 4` cleans it up. It does **not** remove
   the `◀ QuizWalk` back-breadcrumb, which is still visible in both captures;
   that needs a launch from the Home screen rather than from another app.
2. **The numbers are all zero.** `Today 0 / Daily average 0,0 / All time 0` is an
   honest empty state and a poor advertisement. The counts come from saved data,
   so a screenshot pass needs a seeded container — which is a decision, not a
   detail, and it is in "Decisions" below.
3. **The courtyard needs company.** An empty courtyard shows nothing. A capture
   needs either a seeded presence state or a moment when strangers are genuinely
   out.

## App preview: a 26-second loop

886 × 1920 portrait, no narration, music as texture only, nothing that depends
on sound — previews autoplay muted and repeat, so the last frame has to meet the
first one cleanly.

| Time | Shot |
|---|---|
| 0–3 s | Unlit cigarette. A tap. The ember catches. |
| 3–8 s | The burn-down, sped up just enough to read, countdown visible. |
| 8–13 s | Tap "got a light?" — the courtyard opens and two or three strangers are out. |
| 13–18 s | A stranger asks; you give a light; the exchange lands. |
| 18–22 s | The scores: breaks today, daily average, money not spent. |
| 22–26 s | The watch face, complication counting down, then cut back to the unlit cigarette so the loop closes. |

**Poster frame:** set it to about 5 s — the lit cigarette mid-burn — rather than
accepting the default, which would land on the same frame by luck rather than by
choice.

Pacing matters more than coverage here: Apple explicitly warns against quick
cuts, and six shots in 26 seconds is already near the limit of what reads.

## Also available, and currently unused

iOS 27 added **creative assets** — a product page header and a search results
asset, with Figma, Sketch, Photoshop and Pixelmator templates from Apple. Both
are optional. Neither exists for this app. If a search result asset is absent,
the previews and screenshots are used instead, which is a perfectly reasonable
place to leave it for 2.0.

## Decisions this needs

1. **iPad.** `TARGETED_DEVICE_FAMILY = 1,2`, so the app ships to iPad and
   App Store Connect requires iPad 13" screenshots. The 1.3 record has them.
   Nobody in recent memory has run this on a 13" iPad, and a screenshot pass
   would be the first look. The alternative is `TARGETED_DEVICE_FAMILY = 1`,
   iPhone only, which drops the requirement and the iPad customers with it.
2. **Seeded numbers.** Screenshots want plausible counts. Seeding a container is
   normal practice and the app really does count breaks, but it is your listing
   and your call.
3. **The privacy questionnaire**, answered in 2024, still describes an app that
   talked to nobody. 2.0 writes anonymous presence documents to Firestore.
4. **Cigarette imagery** has passed review before, at 1.3 and earlier, so there
   is precedent — but assets must read as 4+, and every screenshot here has a
   cigarette in it.
