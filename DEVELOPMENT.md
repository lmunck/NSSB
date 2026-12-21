# Working on NSSB

## Building and testing

Two schemes and one test target.

```
xcodebuild -project NSSB.xcodeproj -scheme NSSB \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build

xcodebuild -project NSSB.xcodeproj -scheme "NSSB WatchKit App" \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 12 (46mm)' build

xcodebuild test -project NSSB.xcodeproj -scheme NSSB \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

### The live checks

Three tests in `NSSBTests/LiveSynchronyTests.swift` drive the real Firestore
service against the real project, with the second person played by a second
anonymous client over the REST API. They are skipped unless asked for by
name, because they need the network and write real documents:

```bash
TEST_RUNNER_NSSB_LIVE=1 xcodebuild test -project NSSB.xcodeproj -scheme NSSB \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -only-testing:NSSBTests/LiveSynchronyTests
```

The `TEST_RUNNER_` prefix matters: xcodebuild does not pass its own
environment to the test process, it forwards variables with that prefix and
strips it. A plain `NSSB_LIVE=1` skips all three and still reports success.

They exist because the stand-in service has never rejected a write and the
real one has - silently. `setData(from:)` only throws on encoding failures,
so a document the rules refused still looks like a success, still comes back
from the local cache and still fills the first snapshot. Anything that writes
to Firestore should be checked against the server, never against the screen.


Both schemes are shared (`xcshareddata/xcschemes`) and the `NSSB` test action
runs `NSSBTests`, so the commands above work on a fresh clone without Xcode
having to generate anything first. Both have to be shared: once one scheme is,
`xcodebuild` stops generating the others. Building `NSSB WatchKit App` also
builds the `NSSBComplications` extension it embeds.

### CI

`.github/workflows/build.yml` runs the same builds (unsigned, generic
simulator destinations), checks that `NSSBComplications.appex` is inside the
watch app, and runs `NSSBTests` on the first available iPhone simulator, on
every pull request and every push to `main`. It never sets
`TEST_RUNNER_NSSB_LIVE`, so the live checks stay skipped there.

The runner renders several times slower than this machine, which used to
fail the film test about half the time. It no longer does; see "A journey
has to outlast the camera" below before changing anything that times out
there.

The project builds with no warnings of its own. If you add one, it is yours.

### What the tests cover

They cover the things that are hard to notice going wrong:

- **Naming** — that a generated name is always two capitalised words that parse
  back as a pool name, that re-rolling one wheel leaves the other alone, that a
  re-roll is never a no-op, and that the vocabulary never again contains the
  words the old general-English noun list did.
- **Presence** — burn position and clamping, `isLive` flipping exactly at
  `endsAt`, "06:41 there" using their offset rather than ours, and that a
  republished break keeps its id and end time so it cannot be duplicated or
  extended.
- **CigDesign encoding** — that data written before `CodableColor` existed
  still decodes, and that the keys and colour shape have not drifted. This one
  matters most: `CigDesign` is a wire format for the saved file, watch sync,
  share URLs and Firestore.
- **Break statistics** — that a cigarette still burning is not yet counted,
  and that an empty history does not produce NaN.
- **Asking for a light** — the document (eight seconds, lowercase-hex asker
  hash, open until claimed or expired, the giver's burn position surviving the
  wire) and the state machine driven end to end against
  `SimulatedPresenceService`: a light arriving at the last moment is not
  thrown away by the timeout, lighting your own takes the ask down, an
  answered ask leaves no document behind, and only the first light counts.

`BreakAsk.window` is a `var` for the same reason `Date.breakLength` is one —
so the eight seconds can be tested without a test spending eight seconds.
Nothing in the app assigns to it.

## Simulators

Phone and watch must be paired for WatchConnectivity to do anything. The
pairing is per-machine, not in the repository:

```
xcrun simctl pair <phone-udid> <watch-udid>
xcrun simctl list pairs
```

Both devices have to be booted for the pair to show `(active, connected)`.
Without it, `session.isReachable` is always false and sync silently does
nothing - which is why phone/watch sync went unverified for a long time.

An active, connected pair is necessary but apparently not sufficient: as of
this writing both apps run in the foreground on a paired, connected pair and
`isReachable` is still false in both directions, so nothing crosses — neither
the data sync nor the "somebody gave you a light" haptic. Both are written
against the same `WCSession`, so when one works the other does. On a real
phone and watch this is the normal case; between simulators it is a coin
toss.

## Looking at the views

The simulator's automation panel does not work on this machine. It fails with
`Failed to initialize simulator device set`, because it goes looking for a
CoreSimulator framework at a path Xcode 27 no longer uses — Xcode 27 moved the
simulator into `Xcode.app/Contents/Applications/DeviceHub.app` and dropped
`Contents/Developer/Applications` entirely. `xcrun simctl` still boots,
installs, launches and screenshots; it just cannot tap.

**The iOS Simulator control tool can tap, and that is how the App Store
screenshots were taken on 2026-12-05.** This paragraph used to end "so there is
no way to tap through the app from a session and watch what happens", which was
true of the automation panel and of `simctl` and was then read as true of
everything. It is not: attaching to a booted iPhone or iPad simulator and
driving it by tap, swipe and screenshot works. Anything in this file that reads
like "it cannot be used, only photographed" is worth retrying before it is
believed.

Two things about it worth knowing. Tap coordinates are 1:1 with the screenshot:
the tool reports its tap space (`402x874 points` for an iPhone 18 Pro) and the
screenshot is an exact multiple of it, so divide and tap — an earlier note
about scaling coordinates by 1.054 no longer applies and would now miss. And
check what the view does with a *missed* tap before concluding a control is
dead: a tap that lands beside a small control can still do something, on a view
where the whole surface is a target, and that looks like the control working
wrongly rather than like a miss.

The watch is a separate question and still unanswered. Nothing here has been
tried against a watch simulator, so the complication paragraph below stands as
written.

And `DeviceHub.app` itself opens no window here: it runs as an agent process
with no window and no menu bar, so there is nothing to click. A watch simulator
boots, takes an app and answers `pluginkit` perfectly well without it — what
cannot be done is the one thing a watch face needs, which is tapping through
Edit to put a complication in a slot. So the complication's four layouts cannot
be checked from a session on this machine at all, only in Xcode previews or on
a watch — and the previews are no nearer. Xcode is granted at tier "click",
which blocks typing, the menu bar and pop-up menus, and opening the canvas and
pointing it at a small watch needs all three. On 2026-11-29 the inline label
was settled by measuring the string with `NSFont.systemFont` instead, read as
an upper bound because SF Pro on the Mac is a little wider than SF Compact on
the watch. Arithmetic against a known screen width is not a photograph, but it
does answer a question of the form "does this fit".

Accessibility Inspector is the same wall, which is worth knowing before
trying it. It launches, it answers its menu bar — `Window > Show Main Window`
presses fine — and it still has no window any session tool can enumerate, so
there is nothing to screenshot and nothing to query; `app_ax_find` reads the
elements of a screenshot, so it goes down with it. `osascript` is not granted
assistive access either, so System Events cannot count the windows to say
whether one exists at all. Checking accessibility labels from a session on
this machine therefore cannot be done by inspection. What can be done is to
write the spoken strings as pure functions and test those, and then hear the
real thing on a device, which is how the main journey was checked on
2026-11-27.

The watch face's own store looks like a way round it and is not. The selected
face is plain JSON at

```
~/Library/Developer/CoreSimulator/Devices/<watch-udid>/data/Library/NanoTimeKit/
  CollectionStores/GlobalStores/LibraryFaces/Faces/<face-uuid>/face.json
```

and a face with complications in it would name them there. But the key names for
slots are undocumented, the face bundle ids are internal codenames, and
NanoTimeKit drops a complication descriptor it does not recognise — which leaves
an empty slot, which is indistinguishable from a complication that drew nothing.
That is the same trap as "don't trust the watch face picker" in
`docs/KNOWN_ISSUES.md`, one layer down: a guess that half works cannot be told
from a view that is broken, so the answer it gives is worth nothing. Don't spend
the afternoon.

Several drawing bugs were fixed blind before this was addressed, including a
companion that was correctly placed and completely invisible. Two harnesses
in `NSSBTests` close most of that gap. Neither replaces using the app.

### RenderTests — still pictures

`ImageRenderer` draws a view once, with nothing running: no `onAppear`, no
`task`, no timers. It answers "is it there, and where", and nothing about
motion. Views that animate themselves into place therefore render in their
starting position, which is why `BesideYouView` takes a `settled` flag — the
app never passes it, the harness does.

It draws through the app's own views rather than rebuilding the arrangement.
An earlier version assembled the overlay by hand, which made the harness a
second implementation of the thing it was meant to be checking, and a second
implementation cannot catch a mistake in the first.

```
xcodebuild test -scheme NSSB \
  -destination 'platform=iOS Simulator,id=<udid>' \
  -only-testing:NSSBTests/RenderTests
```

It prints the directory it wrote into and the sides the model chose, so the
picture can be checked against the thing that decided it.

### A courtyard with other people in it

The courtyard is the one part of the app that cannot be checked by using it:
it needs other people, and there is one device. Two things cover it, and
neither writes anything to Firestore.

**`RenderTests.testRenderTheCourtyard`** photographs `CourtyardView` with 0,
1, 3, 14, 20 and 40 strangers in it, at a phone size and again at a watch
size, and prints how many of each it drew:

```
  courtyard: 20 out there, 14 drawn
  courtyard-watch: 20 out there, 5 drawn
```

Those are the two caps. The query asks for at most 20
(`Courtyard.fetchLimit`) and the view draws at most `Courtyard.crowd(in:)` —
the nearest of them, so the ones dropped are the small dim ones at the back.

The drawn cap scales with the screen's *linear* size, `sqrt(area) / 41`,
floored at 4 and ceilinged at the fetch limit: 12 on an SE, 14 on a 15 Pro,
15 on a Pro Max, 5 on a 45mm watch. Linear rather than area because what
runs out as the screen shrinks is the distance between dots, and distance is
a length; area falls off twice as fast and strips a watch to one or two. The
divisor is tuned so a phone still lands on 14, which is what it was before
the cap scaled at all — every picture taken of a phone courtyard before this
is still an honest one.

The ceiling is the fetch limit and not by coincidence: drawing more people
than were fetched is a promise the query cannot keep. That is why both
numbers live on `Courtyard` rather than one of them sitting in the
repository where it can drift.

Everybody out there is drawn as a `CourtyardDot` — a dot the colour of the
ember on their cigarette. It used to be a small cigarette at its own burn
position, which said more (you could see who was nearly finished) and could
not be drawn on a watch at all. The dots are deliberately not animated:
twenty breathing dots behind the one cigarette you are meant to be looking at
is a string of fairy lights, and stillness is also what lets a render test
photograph the same courtyard twice.

The names in the pictures are fixed rather than rolled, because a position is
a hash of the name: rolled names would rearrange the courtyard every run and
a picture you cannot compare with yesterday's is half a harness. They are in
the shape the app rolls — an adjective and a noun — for a reason worth
knowing. Depth comes off the *top* of that hash, so names that differ only in
a trailing character share a depth: forty "Stranger N" land on two depths and
photograph as forty cigarettes in two sizes. That is also why
`Courtyard.nearest` breaks a tie on the name. Depth is 16 bits and the
vocabulary makes 153,720 names, so two strangers at the same depth is a
matter of time, and without the tie-break which of them is drawn depends on
the order the snapshot arrived in — the courtyard would swap one stranger for
another between two snapshots containing the same people.

**`-NSSBCrowd <n>`** in the scheme's Run arguments stands the running app in
an invented courtyard of n strangers:

```
xcrun simctl launch <udid> com.lmunck.NSSB -NSSBCrowd 20
```

Debug builds only, and it takes precedence over a configured Firebase
project, so there is no need to unpick the plist to get a crowd. `0` is a
real answer and means an empty courtyard — it is not the same as leaving the
argument off, which goes to Firestore as usual.

Nobody else is made up while it is on: the app's own stand-ins (`StandIn` in
`BreakPresence.swift` - the ones a shipped build sends out every second or
third smoke, and the embers it tops up) are switched off under `-NSSBCrowd`,
so a picture taken of nine people has nine people in it.

One thing to expect: the stand-in honours the query cap it is given, so
`-NSSBCrowd 40` puts 20 on screen and draws 14 of those; past the query cap
is `RenderTests`' job, which has no service under it at all.

The courtyard no longer waits for your own cigarette. It used to be empty
until you lit up, because the listener was attached in `breakStarted` and
torn down in `breakEnded` — so every other minute the app was open it drew an
empty background, which read as "nobody is out here" when it meant "nobody is
looking". The listener's life is now the app's foreground:
`PresenceRepository.enterCourtyard()` on sign-in and on every return to
`.active`, `leaveCourtyard()` on `.background`. Both are idempotent, and
`enterCourtyard` is silent before sign-in — without a uid the service cannot
recognise your own document in the query results, and your own break would be
drawn twice, once in your hand and once as a stranger behind you.

Nothing here reaches the network. Seeding the live collection instead would
be worse than it looks: there is no TTL policy on the project, and
`sweepStale` only clears documents already past the echo window, so an
invented break with a far-off `endsAt` sits there until somebody deletes it
by hand.

#### The courtyard on the watch

The watch draws the same room from the same geometry, and cannot reach it
itself: Firebase is in the iOS target only and should stay there. So the
phone relays it — `WCSessionPhone.tellWatchWhoIsOutThere`, sent on every
change to `presence.courtyard`, as a `BreakCourtyard` on the live channel and
in the application context both, the same two-channel arrangement
`BreakCompany` uses and for the same reason: who is out here is a state, not
an event, so a wrist raised in the middle of it should find the right people
standing there.

The honest limit of the feature, worth saying in a release note rather than
leaving somebody to discover: **no phone running the app, no dots.** A watch
on its own has no way to know whether anybody is out there, and draws an
empty courtyard rather than inventing one.

What crosses is id, rolled name, ember colour and ignition instant — no
country, no offset, no owner hash, no design. The name is what a spot is
computed from, which is why it crosses even though nothing on the watch
prints it: both sides call the same `Courtyard.position(for:)`, so the wrist
stands people exactly where the phone does. A payload that arrives late is
harmless because every guest carries when their own cigarette was lit and
both readers filter on it — an hour-old context draws nobody.

`Courtyard`, `CourtyardDot` and `BreakCourtyard` live in `Shared/` for this
reason. Only `Courtyard.position(for:avoiding:)` stayed on the phone, because
it depends on `CompanionSide` and only a phone has anybody standing beside
you to avoid.

The relay itself is the one part of this that a simulator pair does not
really prove and nothing in the suite covers: `CourtyardTests` checks the
payload round-trips, tolerates missing fields and retires late guests, and
`RenderTests` photographs the dots at watch size, but whether WatchConnectivity
actually delivers wants a phone and a watch.

### LiveViewTests — film

Puts the view in a real `UIWindow` with a real runloop, lets time pass, and
photographs it. This is the only way to see an arrival actually arrive, or to
catch something that appears correctly and then vanishes.

Five things about it are easy to get wrong, and the first two cost an evening
each:

- **Capture.** `drawHierarchy(in:afterScreenUpdates:)` comes back black in a
  test bundle. Render the layer tree instead.
- **Layout.** A view added after the window was shown never gets a layout
  pass on its own here, and its overlay renders as nothing — which looks
  exactly like the bug you are hunting. Call `setNeedsLayout` and
  `layoutIfNeeded` on the root view before every frame.
- **Frame rate.** Render at `scale = 1`. At the device's own scale a
  phone-sized window costs about a second a frame, which is slower than the
  animation being filmed, and a film at one frame a second cannot tell a walk
  from a jump.
- **Measure afterwards.** Working out where somebody is costs about another
  second a frame in a debug build. Capture the whole film into `[UIImage]`
  first and measure it once it is over, or the measuring sets the frame rate.
- **A journey has to outlast the camera.** See below; this one cost a week of
  CI going red about half the time.

With those, a film runs at roughly four frames a second — enough to catch a
cigarette part of the way over, which is the only thing that distinguishes one
view moving from one view being replaced by another.

Two measures. `brightness` gives how much of each vertical third of the frame
is not black, so "somebody is on the left and somebody is on the right" fails
the test rather than waiting for a person to notice a picture. `whereabouts`
subtracts the frame with nobody in it and reports where what is left sits, how
far across it reaches, and how much of it there is — your own cigarette is in
the middle of the screen and outweighs everybody, so it has to be taken away
rather than worked around.

### A journey has to outlast the camera

How fast the film runs is the machine's business. How long the journey takes
is ours, and only the ratio of the two decides whether the walk can be
photographed at all.

The journey's phases are tenths of a second: leaning over takes 0.78s. Film
that at four frames a second and three or four frames land inside it. Film it
on a runner that renders half as fast and one does — and one frame in the
middle of a walk is indistinguishable from a walk that never happened, which
is the exact bug `testTheWalkOverNeverBlinks` exists to catch. So it failed
about half of all CI runs, on code that was correct, including on a commit
that changed only Markdown.

The fix is `VisitorCigaretteView.pace`, which multiplies every duration in
the journey — the animation curves and the pauses between phases together,
or the two drift apart. It is 1 in the app and nothing in the app assigns to
it, for the same reason `BreakAsk.window` is a var. The film test sets it to
3, so leaning over takes 2.34s and a slow machine still gets several frames
inside it.

Measured on this machine by widening the gap between frames to stand in for a
slower renderer, with the runner's own figures read off the `test-log`
artifact of a green run:

| seconds per frame | frames in the walk | caught part way in | verdict |
|---|---|---|---|
| 0.17 (this machine) | 23 | 10 | passes |
| 0.24 (the CI runner) | 19 | 6 | passes |
| 0.64 | 5 | 3 | passes |
| 0.91 | 4 | 2 | passes |
| 1.16 | 3 | 2 | fails, and says why |

The test needs two frames caught part way in. The runner turns out to be
only about a third slower than this machine rather than the several times
the old failures suggested — 0.78s was simply too short for either of them
to photograph reliably, and the runner lost the toss about half the time.
With the journey stretched, the test holds to roughly five times slower than
this machine. Past that it fails on a separate check — "the film is too
sparse to tell a walk from a jump" — so a machine too slow to answer the
question says so instead of blaming the view. If that ever fires, raise
`pace`. Do not lower the counts: they are the difference between somebody
walking and somebody teleporting.

The runner's numbers are not on the console: the workflow pipes test output
through a `grep`, so the lines the film prints are in the uploaded
`test-log` artifact rather than in the job log.

The film also runs until the arrival is over rather than for a fixed number
of frames, because a fixed count is a fixed amount of the machine's time and
not a fixed amount of the journey.

### One view per person

`testTheWalkOverNeverBlinks` exists because of a bug worth not having twice.
Somebody coming over used to be drawn by three views in turn: a cigarette at a
courtyard position, a handoff in a different coordinate space with a different
renderer, and then a companion that appeared afterwards. Each handover was a
frame with nobody in it followed by a cigarette of a different size in a
different place, and from the outside that is three arrivals rather than one.

So: one view per person, held by name, from the courtyard to the end of their
cigarette (`Visitor` / `BesideYouView`). When a handoff ends, that person's
`handoff` goes nil and nothing else about them changes, so SwiftUI keeps the
same view and it carries on moving. `onSettled` is called as the last movement
*begins* rather than after it, so the state behind the view can catch up
without interrupting anything.

Animations go on `.animation(_:value:)` rather than in `withAnimation`. A
`withAnimation` that runs while SwiftUI is still settling a newly inserted view
gets swallowed, and a swallowed arrival is indistinguishable from somebody who
teleported — which is exactly how this was first reported.

### Writing the files out

Both harnesses write into `NSTemporaryDirectory()`, which for a simulator is
a real directory on the Mac, and print the path. They deliberately do **not**
take a path through the environment: `xcodebuild` only forwards variables
prefixed `TEST_RUNNER_`, and one that does not arrive looks exactly like the
tests passing. This project has been bitten by that before — see the live
Firebase checks below.

## Firebase

See `firebase/README.md`. Short version: the app runs without any of it, on a
simulated presence service, until a `GoogleService-Info.plist` and the Firebase
package are both present.

### Rules tests

`firebase/firestore.rules` is load-bearing, and it has a test suite:

```
cd firebase
npm install
npm test
```

That boots the Firestore emulator, runs 108 cases against the rules as
written, and shuts the emulator down again. It takes about twenty seconds, and
the whole of it lives in `firebase/` — nothing in the Xcode project knows the
folder is a Node project.

It needs **Node 20 or newer** (`engines` in `firebase/package.json` says so;
this workstation runs 26 and CI runs 24, and the suite is meant to pass on
both — see the note on the runner below, which is the one place that bit),
**a JVM** because the emulator is a Java program, and the **Firebase CLI** on
`PATH`: `brew install firebase-cli`, or `npm install --global firebase-tools`.
The CLI is deliberately not a devDependency — it is a 250 MB command-line tool
with native install scripts, and vendoring it doubled `node_modules` for
nothing.

**It cannot touch the live project.** The suite runs under project ids that
begin with `demo-`, and a `demo-` project is one the Firebase SDKs refuse to
talk to over the network — there is no credential to leave out and no host to
get wrong. `firebase emulators:exec` is passed `--project demo-nssb` for the
same reason, so the CLI never reads `nssb-13bb9` out of `.firebaserc` either.

One file per collection — `tests/presence.test.mjs`, `asks.test.mjs`,
`waits.test.mjs`, and `nothing-else.test.mjs` for the catch-all. Each opens
its own project id (`tests/courtyard.mjs`), so the files can run in parallel
without one file's `clearFirestore()` emptying another's collection. The runner
is `node --test`; there is no test framework to learn and no config file.

The emulator is also the only honest place to put two clients against each
other — the other half of the courtyard that one device cannot reach. That is
what the races here are: two signed-in uids reaching for the same ask or the
same free chair, with the server deciding, which is not something a single
device or a `-NSSBCrowd` courtyard full of invented strangers can show you.

That command takes no path on purpose. `node --test tests/` works on Node 26
and on Node 24 means "run the file `tests`", which fails with *Cannot find
module* and reports one failing test called `tests` — which is how it was
first found, on CI rather than here. With no argument the runner searches the
working directory for the default patterns (`*.test.mjs` among them, and
`node_modules` excluded), which it has done since Node 18. Leave it bare.

What is asserted, for all three collections: an owner hash that is not yours
and one rolled for a different document, a document born already claimed or
paired, the wrong lifetime (and the exact second at the edge of each window),
backdating, scheduling into the future, a nameless cigarette and a name over
thirty-two characters, answering your own ask or keeping yourself company, a
second person answering one that is already answered, un-answering it,
answering while quietly editing the ask itself, a `litAt` in the past or the
future, deleting somebody else's fresh document, and deleting one that only
just expired. Each refusal sits next to the case it must not refuse: the first
answer, the first person into the free chair, the owner's own delete, the
sweep of an hour-old document, and the republish of a break the app was killed
during.

Two things the suite found that are worth knowing before you read it:

- **The presence update rule is not "no updates at all."** It permits the
  owner to republish the same break — same times, same name, same hash — which
  is what happens when the app is killed mid-cigarette and comes back.
  Extending a break, renaming one, and anybody else's edit are all refused.
- **An ask may be created already expired.** Unlike `presence`, which requires
  `endsAt > request.time`, the `asks` create rule pins the *length* of an ask
  and how far ahead it may be dated but never says it must still be running.
  Harmless — every reader filters on `expiresAt`, and it becomes sweepable
  litter five minutes later — so the rule was left alone. The case is asserted
  as it behaves, with a comment, so that adding `expiresAt > request.time` one
  day fails a test that says what changed.

When a test fails and you need the clause that said no, `RULES_TEST_VERBOSE=1
npm test` puts the SDK's `PERMISSION_DENIED` back on the console with the rule
line numbers in it. It is off by default because every refusal the suite
asserts logs one, and a hundred of them bury the report.

CI runs this: the `rules` job in `.github/workflows/build.yml`, on
`ubuntu-latest` rather than macOS, because it needs Node and a JVM and not
Xcode — a tenth of the runner cost of the Swift jobs.

What the emulator still does not cover is the app's own writes: real anonymous
sign-in, and whether `FirestorePresenceService` sends what these tests think it
sends. For that, a change is still worth one pass against the live project —
sign in anonymously two or three times over the Identity Toolkit REST API,
write scratch documents with the Firestore REST API using those tokens, check
each one is allowed or refused as the rule says, and delete them again. That
is how the `asks` rules were first checked, before this suite existed.

**Do not conclude a write worked because the app looked happy.** `setData(from:)`
only throws if *encoding* fails: a rejected write still goes to the local cache,
the listener attaches, and the first snapshot comes back from that same cache
with the document in it. Both devices showed each other while the server held
nothing. Every write in `FirestorePresenceService` therefore encodes first and
then awaits the untyped `setData` / `updateData`, and anything being verified is
read back from the **server**, not from a screen.
