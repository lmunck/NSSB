# App Store listing for 2.0

Written 2026-12-02, the day build `2.0 (1)` was uploaded, as a proposal.
The copy was accepted and written to the 2.0 version record on 2026-12-03.
**The assets were replaced on 2026-12-05**, the age rating was answered the
same day, and App Store Connect was asked what it still wants: see "What
stands between 2.0 and review", which is the part to read first.
Nothing has been submitted for review. Requirements below were read from Apple's own pages
on 2026-12-02 ([asset best practices](https://developer.apple.com/app-store/asset-best-practices/),
[screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications),
[app preview specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications))
rather than from memory, because the required iPhone size has changed since 1.3
went out.

## What stands between 2.0 and review

Five things, and none of them can be done from a session. The first three are
App Store Connect's own answer: on 2026-12-05 the 2.0 version was added to a
draft submission through the API (`POST /v1/reviewSubmissionItems`), which is
refused with a list of everything missing. That is a better readiness check
than any amount of reading. The draft is still there, empty and unsubmitted
(`reviewSubmissions/e5bed1b4`, state `READY_FOR_REVIEW`, which is App Store
Connect's name for "not sent yet"): it refuses to cancel a submission that was
never submitted, and **Add for Review** will fill the same one.

1. **Upload build `2.0 (2)` and attach it.** `2.0 (1)` is on the record's
   account but predates #19 and everything in the pull request this document
   was last changed in, so it is not the app the screenshots show. A signed
   Release archive of `2.0 (2)` is in Xcode's Organizer, built from that pull
   request's branch. *Distribute App → App Store Connect → Upload*, then pick
   the build on the version page. It could not be uploaded from a session:
   neither API key may use cloud-managed distribution certificates, and
   `xcodebuild -exportArchive` says so in as many words.
2. **Review contact.** First name, last name, phone (`+45 …`) and email are
   required and all four are empty. `scripts/asc-record.mjs` used to say this
   was normal. It is not.
3. **Review notes.** Written, in "Notes for App Review" below, and not on the
   record, because App Store Connect will not save notes without the contact.
   Paste them in when filling in 2.
4. **The privacy answers**, under App Privacy. Still 2024's, which describe an
   app that talked to nobody. See "Privacy answers" below. They are published
   the moment they are saved, for 1.3 as well, which is why nobody but the
   owner should save them.
5. **`nulkommafire.com` does not resolve.** It is the Privacy Policy URL, the
   Support URL and the Marketing URL on the record, and both of the first two
   are required and are opened by review. The domain is still registered
   (created 2019, renewed 2026-11-28, expires 2027-11-27) but its DNS zone is
   gone: all of `ns1`–`ns3.simply.com` answer `REFUSED` for it, while they
   answer for `lmunck.com`, and a validating resolver returns `SERVFAIL`
   because the registry still publishes a DS record for a zone that is not
   there. Restore the zone at the host, or point the three URLs somewhere
   that works. The same domain is the contact address in the app's info
   panel - see `docs/KNOWN_ISSUES.md`.

Then **Add for Review**, and **Submit**.

What was done on 2026-12-05, so that nobody does it twice:

- **Every screenshot replaced** with captures of 2.0, and the three display
  sizes Apple no longer asks for dropped along with all three app previews,
  which were films of 1.3. Each of the 24 pictures and 3 films removed has a
  twin with the same checksum on the 1.3 record, which is on sale and was not
  touched, so nothing was lost.
- **Nine age-rating questions answered.** Apple's 2025 questionnaire added
  them and they had never been answered, which blocks submission. None of the
  existing answers was changed and the rating did not move. See "Age rating".
- **Two things in the app a reviewer would have met**, fixed in the same pull
  request: a typed cigarette name could reach strangers in the courtyard, and
  the info panel was headed "v1.3 Update".
- **The first-run introduction removed**, in the same pull request and by the
  owner's decision, and its sentence taken out of "What's New". The archive in
  the Organizer was built after that, so it is the app without it. No
  screenshot showed a card, so the pictures did not have to be taken again.

## What is on the record now

Written to the 2.0 record on 2026-12-03 and read back from the server, not
taken from the uploader's reply. **Re-read it with `scripts/asc-record.mjs`
rather than trusting this table** — it needs an App Store Connect API key and
the issuer ID, and its header says where both come from. Every row below was
read back that way on 2026-12-05, after the assets were replaced.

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
| What's New | same | **Written** — 550 characters, one sentence shorter since 2026-12-05 |
| Screenshots | same | **Replaced 2026-12-05** — 5 sets, 19 images, all `COMPLETE` |
| App previews | same | **None** — 1.3's three removed, nothing put in their place |
| Age rating | `ageRatingDeclarations/2b7b1610` | **Answered 2026-12-05** — still 17+ |
| Review contact and notes | `appStoreReviewDetails/55d65b2f` | **Empty** — required |
| Build | the version record | **Not attached** — `2.0 (2)` is not uploaded yet |

| Screenshot set | Images | Pixels | Captured on |
|---|---|---|---|
| `APP_IPHONE_67` | 5 | 1320 × 2868 | iPhone 18 Pro Max |
| `APP_IPHONE_61` | 5 | 1206 × 2622 | iPhone 18 Pro |
| `APP_IPAD_PRO_3GEN_129` | 5 | 2064 × 2752 | iPad Pro 13-inch (M5) |
| `APP_WATCH_ULTRA` | 2 | 422 × 514 | Apple Watch Ultra 4 |
| `APP_WATCH_SERIES_10` | 2 | 416 × 496 | Apple Watch Series 12 (46mm) |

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

It ended with a fifth paragraph until 2026-12-05: "And a short introduction the
first time you open it, so the courtyard isn't a mystery." The introduction was
removed from the app that day and the sentence from the record with it, read
back at 550 characters.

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

### What was actually taken

Five on each phone and the iPad, two on each watch, on 2026-12-05. They are
plain captures with no caption laid over them: the table above is still the
plan for a designed set, and a caption is a decision about typography that a
session should not make for a listing. Plain captures are submittable, they
show the app that is being submitted, and they can be replaced at any time
before or after review.

| # | File | What it shows |
|---|---|---|
| 1 | `01-lit` | The cigarette about a quarter burned, named, the courtyard behind it |
| 2 | `02-courtyard` | A stranger tapped: rolled name, flag, day or night |
| 3 | `03-asking` | "got a light?" asked - "asking the courtyard", the bar draining |
| 4 | `04-savings` | The score row as money: today, daily average, all time |
| 5 | `05-designer` | Reminders, the price of a pack, and the designer |

Three of the planned six are not there. **A light being given** needs a second
person: the stand-in courtyard does not answer an ask, so the capture is of
the asking. **The complication** cannot be put on a watch face from a session
at all (`DEVELOPMENT.md` → "Looking at the views"), so the watch shows the
app. And the lit cigarette and the scores ended up in the same picture.

The three things that stood in the way on 2026-12-02 were settled like this:

1. **The status bar** is overridden with `simctl status_bar`, and the app is
   started with `simctl launch`, which leaves no `◀ QuizWalk` breadcrumb. The
   clock reads `09.41` rather than `9:41` because the simulators are set to a
   Danish region and the status bar follows the system, not the app. A watch
   simulator refuses the override, so the watch pictures show the real time.
2. **The numbers** are seeded: `scripts/seed-screenshots.py` writes about three
   months of breaks into the simulator's saved file, 223 in all and three
   today. That was decision 2 below, and it was taken.
3. **The company** is `-NSSBCrowd 9`, the Debug-only stand-in courtyard. Nothing
   in the pass reads or writes Firestore.

To do it again: boot the simulator, install a Debug build, run the app once,
seed, launch as the seeding script's header says, `xcrun simctl io <udid>
screenshot`, strip the alpha channel (`simctl` writes one and App Store
Connect refuses it, a few seconds after accepting the upload), and then
`scripts/asc-screenshots.mjs <displayType> <folder>`. `appstore-assets/` is
ignored by git on purpose; the record is where the pictures live.

## App preview: a 26-second loop

**There is no preview on the 2.0 record.** The three it inherited showed 1.3
and were removed on 2026-12-05. A preview is optional; what follows is still
the plan for one, and Apple asks for it to be filmed on a real device.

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

## Notes for App Review

Not on the record yet - see item 3 at the top. Paste as they stand.

```
Non-Smoking Smoke Breaks is a five-minute break timer drawn as a cigarette. Nothing is smoked, sold or promoted: the point of the app is to take the break without the cigarette. The imagery is unchanged from versions 1.0 to 1.3.

NO ACCOUNT
There is no sign-in and nothing to log in to. No demo account is needed.

NEW IN 2.0: THE COURTYARD
While the app is open, other people who are on a break at that moment are drawn as coloured dots behind the cigarette. Tapping a dot shows a name, a country flag and whether it is day or night where they are.

- Names are not typed. Each one is two words rolled from a fixed vocabulary built into the app (for example "Olive Terrace"). There is no text entry, chat, messaging, profile, photo or other user-generated content anywhere in the app, and no way to contact another user.
- "got a light?" sends a fixed request to everybody currently on a break. Somebody can answer it with one tap. No text is exchanged.
- This uses Firebase anonymous authentication and Cloud Firestore. A break is published as a short-lived document: the rolled name, a country code taken from the device's region setting, a time-zone offset, the cigarette's colours and the start and end time. It is not linked to the person and two breaks cannot be connected to each other. Finished breaks can stay visible as very faint dots for up to an hour and are then gone. No location services, no tracking, no advertising, no analytics.

IF THE COURTYARD IS EMPTY WHEN YOU TEST
It only shows people on a break right now, so at a quiet moment there may be no dots. To see it working with two devices:
1. On device B, tap the cigarette to start a break. B appears as a dot on device A.
2. On device A, tap "got a light?". A appears on device B as an unlit cigarette; tap it on B and A's cigarette is lit.

APPLE WATCH
The watch app starts and shows breaks and stays in step with the phone. The complication (listed as NSSB) shows today's breaks, or counts down while a break is running.

OTHER
Reminders are local notifications only. The minimum iOS version is now 17.0 (it was 16.0).
```

"No text entry" was not true until the pull request that added this section:
a name typed in 1.x, or carried in a share link, went to the courtyard as it
stood. `courtyardName(for:)` in `Shared/Logic/CigNamer.swift` is what makes
the sentence safe to send, so `2.0 (1)` must not be the build it is sent with.

## Age rating

Written to the editable `appInfo` on 2026-12-05 and read back. These are the
owner's declaration and were answered from the code, so **check them on the
App Information page before submitting** - two are judgements.

| Question | Answer | Why |
|---|---|---|
| Advertising | No | There is none |
| Loot boxes | No | There is nothing to buy |
| Parental controls | No | |
| Age assurance | No | |
| Guns or other weapons | None | |
| Messaging and chat | No | An ask for a light is a fixed signal; no text can be sent |
| Social media | No | **Judgement.** No profiles, posts, followers or feed, and nobody can be found again |
| User-generated content | No | **Judgement.** Names come from the app's vocabulary and nothing is typed or uploaded. A cigarette's colours are the only thing a stranger sees that somebody chose |
| Health or wellness topics | **Yes** | The listing's own keywords are `quit`, `nicotine` and `cravings`. Answering yes costs nothing at 17+; answering no and being disagreed with costs a rejection |

Unchanged from 2024: alcohol, tobacco or drug references `FREQUENT_OR_INTENSE`,
which is what makes it 17+, and everything else `NONE` or no.

## Privacy answers

Not available through the API, and saving them publishes them at once on the
live page. What the 2024 answers have to stop saying is that nothing is
collected. `Shared/PrivacyInfo.xcprivacy` already declares what the app's own
code sends, and the questionnaire should agree with it:

- **Other Data** - the presence document: a rolled name, a country code from
  the region setting, a time-zone offset, colours, two timestamps. Used for
  App Functionality, **not** linked to the user, **not** used for tracking.
- **Identifiers → User ID** - the anonymous Firebase account. This is the one
  the manifest's own comment says "wants a decision". The id never appears in
  a document (`ownerHash` is `sha256(uid + breakId)`), but Firebase
  Authentication does hold it, and Google's guidance for Apple's privacy
  questions is the thing to answer from rather than this paragraph.

Not location: the country is the device's region setting and no location API
is called. Not contact info, not usage data, no third-party advertising or
analytics SDK. The privacy policy at the Privacy Policy URL has to say the
same once that URL loads again.

## Decisions, and what became of them

1. **iPad - settled, and not by choosing.** `TARGETED_DEVICE_FAMILY = 1,2`
   stays. An app that has shipped for iPad cannot drop it in an update, so
   the alternative this document used to offer was never available. The app
   was run on a 13-inch iPad for the first time on 2026-12-05: every screen
   in the shot list works, and the pictures on the record are of it.
2. **Seeded numbers - taken.** 223 breaks, three today, a pack at $12.
3. **The privacy questionnaire - open.** Item 4 at the top.
4. **Cigarette imagery** has passed review before, at 1.3 and earlier, so
   there is precedent - but assets must read as 4+, and every screenshot here
   has a cigarette in it. Unchanged, and still the likeliest question from
   review. The first paragraph of the review notes is there for it.
