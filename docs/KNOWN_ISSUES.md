# Known issues

Six. **Nothing here stops the app working**, and one of them stands between it
and other people's phones: three are limits to live with, two are corners
nobody has checked, and one came out of a readiness survey on 2026-11-27 and is
about shipping rather than about the code.

The watch path is no longer among them: background sync, the complication
installing, rendering, counting down through a real break and rolling the count
over at the end are all verified on hardware (2026-11-21 to 2026-11-24). Those
entries are deleted rather than kept as history — `git log docs/KNOWN_ISSUES.md`
has the record if it is ever wanted.

The courtyard is explained now, which closes the entry that said nothing
explained it: `NSSB/Views/IntroductionView.swift` is four cards shown once on
first launch, and the info panel has a line that puts them back up.

The inline label came off the list by being measured rather than looked at. `"12
non-smoking breaks"` needs roughly 155-180pt with its symbol, and a 40mm watch
is 162pt wide bezel to bezel, so it was truncating at one digit as well: the
entry had the variable wrong, and the digit count was never what decided it.
It says `"12 breaks today"` now, which clears the small watches with room and
is what the rectangular and corner families already said. The glance the entry
asked for was not available either — `DEVELOPMENT.md` → "Looking at the views"
has why the preview canvas is as far out of reach from a session as the watch
face picker is.

Accessibility is not on this list either, and that is a decision rather than an
omission. The main journey did go through a VoiceOver pass (2026-11-27): the
cigarette is one button that says which cigarette it is, whether it is lit and
how long is left, both score views read "Today, 3 breaks" rather than three
loose scraps, and the watch score was heard on an Ultra 3 on 2026-11-29. What
was still open — adjustable actions on the hue controls, grouping each stranger
in the courtyard, nine tap targets without a button trait, and a Dynamic Type
pass — came off the list on 2026-11-29 by the owner's decision. Rolling a
cigarette by eye is a visual design tool, and it is accepted that it does not
carry to somebody who cannot see it. Don't re-open it as a finding.

| # | Issue | Needs |
|---|---|---|
| 1 | Phone edits reach the complication late | nothing |
| 2 | `breaks` can only grow | nothing |
| 3 | One warning on CI, not ours | nothing |
| 4 | Watch sync between simulators | a check |
| 5 | Firestore rules untested | a test suite |
| 6 | App Check is not enforced | a console switch |

---

## Design limits — nothing to do

### 1. Phone edits reach the complication late

Application context reaches the watch when the watch app next runs. A phone-side
`transferCurrentComplicationUserInfo` would push sooner, if that ever matters.

### 2. `breaks` can only grow

Merging two devices is a union, so a break can never be removed. Fine while
nothing deletes breaks. A future reset feature needs a tombstone or a reset epoch.

### 3. One warning on CI, and it is not ours

"Metadata extraction skipped. No AppIntents.framework dependency found." Not the
project's code — Xcode's AppIntents metadata step, which the app does not use.

This entry used to list two. The other was `PresenceRepository.swift:973`, "no
'async' operations occur within 'await' expression", and it was the project's
own: the departure timer's `Task` already ran on the main actor, so the `await`
marked a hop that never happened. Dropped in 81de278, and the warning went with
it. Checked on the green `main` run of 2026-11-25, where the AppIntents line is
the only `warning:` left, so `DEVELOPMENT.md`'s claim that the project builds
without warnings of its own is now true rather than nearly true.

---

## Not checked yet

### 4. Watch sync between simulators

`DEVELOPMENT.md` says `isReachable` can stay false on a paired, connected
simulator pair. Application context may still get through. Nobody has checked.

### 5. Firestore rules have no automated tests

See `DEVELOPMENT.md` → "Rules tests (not set up)".

---

## Before other people have it

One thing found by reading the project through on 2026-11-27 with the
question "could this go to testers tomorrow". It is not a bug.

### 6. App Check is not enforced

The client half is done: App Attest on device, the debug provider on a
simulator, installed before `FirebaseApp.configure()`. **It changes nothing
until enforcement is switched on in the Firebase console**, and that is not
a step to take blind — turning it on locks out every build in the wild that
cannot attest. `firebase/README.md` → "6. App Check" has the order.

The app was registered with App Attest on 2026-11-29 and the server stopped
refusing the token. What still appears in a **test** run is
`SecItemCopyMatching (-34018)` — a keychain error the test host has had all
along, with or without App Check, and the first link in the chain that ends
in `Presence - count failed: Missing or insufficient permissions`. A plain
app launch logs none of it. `firebase/README.md` → "6. App Check" tells the
two errors apart.

Until then the position is unchanged: auth is anonymous and the API key
ships inside the binary, as it must, so anyone who pulls the key can mint a
token and write to the courtyard. `firebase/firestore.rules` is what keeps
that bounded — durations capped, impersonation blocked by a per-break
`ownerHash`, races settled server side, litter collectable by anyone — so
the worst case is junk documents and the bill for them rather than anything
lost.

### One small one that is not worth an entry

There is no string catalogue — the app is English, which is fine as a
decision and less fine as an oversight.

---

## Setup: the App Group

`group.com.lmunck.NSSB`, on the watch app and on `NSSBComplications`. Without it
the complication cannot be fed, and `SharedContainer` logs exactly that rather
than failing quietly.

Signing in to Xcode is enough on a machine that is already set up — automatic
signing makes profiles carrying the group. Only a real step on a fresh account,
and only if a device build fails on provisioning: add it under Signing &
Capabilities.

## Trap: "mismatched platform" is not a problem

Xcode says this about a device that does not match the **selected scheme**. With
the iOS `NSSB` scheme active, the watch is listed as incompatible; with
`NSSB WatchKit App` active, the iPhone is, in the same words. Switch the scheme.

Ask instead of guessing:

```
xcodebuild -showdestinations -scheme "NSSB WatchKit App" -project NSSB.xcodeproj
```

## Trap: installing on the watch

**The build number is hardcoded, so bump it when a build has to replace one.**
`CURRENT_PROJECT_VERSION` and `MARKETING_VERSION` are literals in
`project.pbxproj` — nothing derives them from the build. iOS reads them to decide
whether the copy on the watch is stale, so two builds carrying the same numbers
are the same build as far as it is concerned: a watch app that gained a
complication looks identical to the one already installed and is never replaced.
The old copy keeps working, which is what makes this so slow to spot. Restarting
the watch does not help.

It is `1.3 (2)` as of 2026-11-27, raised from `(1)` for the iOS app, the watch
app and `NSSBComplications` together — App Store Connect wants the embedded watch
app and its extension to agree, so they move as a set and `NSSBTests` keeps its
own. Raise it again whenever a build is meant to land on a watch through the
iPhone's Watch app.

**What it looks like when it bites.** On 2026-11-27 the complication drew today's
count on every family during a live break, with no cigarette and no countdown.
That is exactly what the current code draws when `breakStarted` is nil in the
snapshot, so it reads as a sync or App Group fault and sends you into the data
path — where everything is fine, because the extension running on the watch is
simply an older one. Before suspecting the data, check which build is installed.

`devicectl` never asks the question, so a direct install is the way out:

```
xcrun devicectl device install app --device <watch-udid> <path-to>/NSSB.app
```

Pairing the watch as a development device avoids it, because Xcode installs
directly. Get the UDID from `xcrun devicectl list devices`, then:

```
xcodebuild -project NSSB.xcodeproj -scheme "NSSB WatchKit App" \
  -destination 'id=<watch-udid>' -configuration Debug \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration build
```

The two provisioning flags matter the first time: a newly trusted watch is in no
profile yet, and without them the build fails with "doesn't include the currently
selected device" on a device Xcode can see perfectly well. Then:

```
xcrun devicectl device install app --device <watch-udid> \
  ~/Library/Developer/Xcode/DerivedData/NSSB-*/Build/Products/Debug-watchos/NSSB.app
```

Installing through the iPhone's Watch app instead means deleting the watch app
first, or bumping the build number.

## Trap: don't trust the watch face picker

A complication that is missing and one that never registered look the same there,
and it is listed under the app name (**NSSB**), not under "Non-Smoking Breaks".
On a simulator, ask watchOS directly:

```
xcrun simctl spawn <watch-sim-udid> pluginkit -mAv -p com.apple.widgetkit-extension
```

`com.lmunck.NSSB.watchkitapp.complications` appears the moment the watch app is
installed.
