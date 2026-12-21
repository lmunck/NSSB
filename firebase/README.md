# Firebase setup

The code is written and compiles without any of this. Until the steps below
are done the app runs on `SimulatedPresenceService` and behaves exactly as it
did before — nothing is sent anywhere.

Three of these steps need a Google account, so they have to be done by hand.

## 1. Create the project

In the [Firebase console](https://console.firebase.google.com):

- New project, no Google Analytics needed.
- Add an iOS app with bundle id `com.lmunck.NSSB`.
- Download `GoogleService-Info.plist` and drop it into the `NSSB` target.

`FirebaseApp.configure()` only runs when that file is present, so adding it is
what switches the app from the simulated service to the real one.

## 2. Add the SDK

In Xcode: File → Add Package Dependencies →
`https://github.com/firebase/firebase-ios-sdk`

Add these three products to the **NSSB** target only — not the watch target,
which has no presence of its own yet:

- `FirebaseAuth`
- `FirebaseFirestore`
- `FirebaseCore`

`FirestorePresenceService.swift` is wrapped in `#if canImport(FirebaseFirestore)`,
so it compiles to nothing until the package is there and lights up by itself
once it is.

## 3. Turn on anonymous auth

Console → Authentication → Sign-in method → Anonymous → Enable.

Anonymous only. Nothing in a presence document identifies a person beyond a
country code and a cigarette they rolled themselves, and it should stay that
way.

## 4. Deploy the rules and the index

```
cd firebase
firebase use --add          # pick the project you just created
firebase deploy --only firestore:rules,firestore:indexes
```

`firebase.json` in this folder is what points the CLI at the two files, and
`firebase use --add` writes a `.firebaserc` with the project id.

`firestore.rules` is the interesting file. It enforces the parts of the design
that must not be left to the client:

- you may only publish as yourself
- a break cannot last longer than six minutes, be backdated, or be scheduled
- a published break is immutable except for the owner republishing the same
  break, so a name cannot be swapped and a break cannot be extended mid-break
- an ask and a wait each permit exactly one `claimed` / `paired` transition,
  so the race between two people answering is settled by the server
- an asker may answer their own ask only in the name of a break that is still
  lit and says it lights anybody who asks (`autoLight`), and nobody else may
  name a break in an answer at all
- every other path is denied, `stats/` included — the scheduled function that
  was going to write one was never needed, and never written

Do not change these by hand and hope. There is a test suite: `npm test` in
this folder boots the Firestore emulator and checks every rule above, allowed
cases and refused ones alike. See DEVELOPMENT.md → "Rules tests".

## 5. Document cleanup (no TTL)

**There is no TTL policy on this project, and that is deliberate.**

Firestore TTL requires the Blaze plan — the API refuses with
`PERMISSION_DENIED: Project has billing disabled`. Neither the Google Cloud
console nor `gcloud` can set one on Spark, so this is not an oversight you can
click your way out of.

The app cleans up after itself instead, in three places:

| when | what happens |
|---|---|
| cigarette burns out | `breakEnded()` deletes the document |
| break cancelled | same path, same delete |
| app killed mid-break | the break id is persisted, and the next launch deletes it |

The third case is the one TTL would normally cover. `PresenceRepository`
stores the live break's document id in `@AppStorage`, and only clears it after
a *successful* delete — so a failed cleanup retries on the next launch rather
than leaking the document.

What is left uncovered: a break whose app is killed and then never opened
again. That document stays until someone adds a TTL policy. It is invisible
either way, because every reader filters `endsAt > now`, so this is a storage
question rather than a correctness one.

If the project ever moves to Blaze, this is the whole job:

```
gcloud firestore fields ttls update endsAt --collection-group=presence --enable-ttl
```

(`--database` defaults to `(default)`, despite the synopsis listing it as
required.) Allow ten minutes or more for the policy to become active.

## 6. App Check

The app ships with App Check wired in (`NSSBApp.installAppCheck`): App Attest
on device, the debug provider on a simulator, installed before
`FirebaseApp.configure()` so the first requests of a launch are attested too.

**Nothing is enforced until you switch it on here, and the order matters.**
Turning enforcement on before the clients in the wild can attest locks those
clients out of the courtyard.

1. **Firebase console → App Check → Apps.** Register the iOS app with the
   **App Attest** provider. You need the Team ID (`3JMZLMZVTS`) and the
   bundle ID (`com.lmunck.NSSB`).
2. **Leave enforcement off.** The console starts showing a breakdown of
   verified against unverified requests as builds with this code reach
   people.
3. **For a simulator or a fresh checkout**, run the app once and look in the
   Xcode console for a line containing a debug token UUID. Paste it into
   **App Check → Apps → ⋮ → Manage debug tokens**. One token per machine;
   they are as good as a key, so do not commit one.

   Two different errors turn up around this, and they mean opposite things.

   **`The server responded with an error`** — the console has never heard of
   this token. The exchange is refused, Firebase falls back to a placeholder,
   and the request goes through anyway because enforcement is off. Ironically
   it is proof the client works: something reached the App Check server and
   was turned away by name. Register the token and it stops. Turn enforcement
   on *without* registering it and the requests stop instead.

   **`SecItemCopyMatching (-34018)`** — `errSecMissingEntitlement`, a keychain
   failure, and nothing to do with App Check. It appears when the app runs
   inside the unit-test host, which has no keychain access group of its own.
   `main` showed the same thing before App Check existed, as
   `FIRAuthErrorDomain code 17995 - An error occurred when accessing the
   keychain`, and it is the first link in a chain worth recognising: no
   keychain, so anonymous sign-in fails, so the `stats/live` read goes out
   unauthenticated, so the rules deny it and the log says
   `Presence - count failed: Missing or insufficient permissions`. All four
   lines are one cause, all four are test-host only, and a plain app launch
   shows none of them.

   This project's iOS app was registered with App Attest, and this machine's
   simulator token added, on 2026-11-29. Enforcement is still off.
4. **Only when the unverified share has gone to roughly nothing**, switch
   enforcement on for **Cloud Firestore**. Anyone on an older build stops
   being able to read or write presence at that moment, so it is worth
   knowing what the oldest build still in use is before clicking it.

Enforcement is per product, so Firestore and Authentication are separate
switches. Only Firestore matters here.

## Costs

Reads are the only thing worth watching. The design keeps them bounded:

- the courtyard query is capped at 20 documents
- the listener is attached when a break starts and detached when it ends,
  never left running on a background screen
- the live count comes from a single `stats/live` document written by a
  scheduled function — never from counting the collection

A five-minute break is a handful of reads. Counting the collection on every
open would be the one thing that turns this into a bill.
