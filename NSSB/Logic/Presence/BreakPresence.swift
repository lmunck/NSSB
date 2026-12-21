//
//  BreakPresence.swift
//  NSSB
//

// One live smoke break, as everyone else in the courtyard sees it.
//
// Deliberately small. No city, no distance, no break stats, no way to reach
// the person afterwards - and the document is deleted when the cigarette goes
// out, so there is no record anywhere of who stood next to whom.

import Foundation
import SwiftUI
import CryptoKit

enum BreakOwner {
    
    /// Must match `hashing.sha256(request.auth.uid + breakId).toHexString().lower()`
    /// in firestore.rules exactly, or every write is denied.
    ///
    /// Hex rather than base64 deliberately. Base64 has two ways to disagree -
    /// padding, and the URL-safe alphabet - and when the two sides disagree
    /// the only symptom is a permission error from a rule that looks correct.
    /// Hex has one representation and a case convention.
    static func hash(uid: String, breakId: String) -> String {
        let digest = SHA256.hash(data: Data((uid + breakId).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

/// What anybody in the courtyard is ever told about somebody else: a rolled
/// name, a region code they may have withheld, and an offset from GMT. Never a
/// city, never a distance, never GPS.
///
/// Shared by a live break and an ask for a light, because both stand in the
/// same courtyard and are told the same way.
protocol CourtyardStranger: CourtyardPlaceable {
    var country: String? { get }
    var tzOffset: Int { get }
}

extension CourtyardStranger {

    /// The hour where they are, 0 to 23.
    func localHour(at now: Date = .now) -> Int {

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: tzOffset) ?? .gmt

        return calendar.dateComponents([.hour], from: now).hour ?? 0
    }

    /// What it is like where they are.
    ///
    /// This used to be their clock, "06:41 there", and the clock was wrong
    /// for the job. A time of day is a number you end up reading against
    /// your own, and next to a cigarette that is already counting down it
    /// read as a second timer. What you actually want to know is whether
    /// somebody is out there before work, in the middle of their afternoon,
    /// or standing in the dark - their context, not their minutes.
    ///
    /// Weather would say it better still, and is not on offer: it would need
    /// to know where they are far more precisely than a country, and this
    /// app does not ask that of anybody.
    func daylight(at now: Date = .now) -> Daylight {

        switch localHour(at: now) {
        case 5...7:   return .dawn
        case 8...16:  return .day
        case 17...20: return .dusk
        default:      return .night
        }
    }
}

/// Roughly where somebody is in their own day.
enum Daylight: String, Equatable {

    case dawn, day, dusk, night

    var symbol: String {
        switch self {
        case .dawn:  return "sunrise"
        case .day:   return "sun.max"
        case .dusk:  return "sunset"
        case .night: return "moon.stars"
        }
    }

    /// Spoken aloud for anybody who cannot see the symbol.
    var spoken: String {
        switch self {
        case .dawn:  return "early morning there"
        case .day:   return "daytime there"
        case .dusk:  return "evening there"
        case .night: return "night there"
        }
    }
}

struct BreakPresence: Codable, Equatable, Identifiable, CourtyardStranger {
    
    /// Identifies the break, never the person. A new one every time, so two
    /// breaks by the same user cannot be linked together by anyone reading.
    let id: String
    
    /// Proof of ownership that is useless to everyone else.
    ///
    /// This used to be the raw anonymous uid, which the security rules need
    /// but which any signed-in client could also read - and since every break
    /// by one person carried the same uid, their breaks were linkable by
    /// anyone reading the collection. Firestore rules are per-document and
    /// cannot hide a field, so the only way to keep a uid private is not to
    /// store one.
    ///
    /// sha256(uid + breakId) still lets the rules verify ownership, because
    /// they can recompute it from request.auth.uid. But it is different for
    /// every break, so it links nothing.
    let ownerHash: String
    
    let startedAt: Date
    
    /// startedAt + Date.breakLength.
    ///
    /// Every reader filters on this, so a break disappears from the courtyard
    /// at the right moment whether or not its document has been deleted yet.
    /// It is also the field a Firestore TTL policy would watch, if one is ever
    /// added - that needs the Blaze plan, so for now the app deletes its own
    /// documents instead. See firebase/README.md.
    let endsAt: Date
    
    /// "Charcoal Gull" - rolled from the vocabulary, never typed by anyone.
    let name: String
    
    /// Region code from the device locale. Never GPS, and optional, because
    /// there are places where showing a flag is not a neutral act.
    let country: String?
    
    /// Seconds from GMT, so the courtyard can say "06:41 there" without ever
    /// knowing where "there" is.
    let tzOffset: Int
    
    /// A var because it can change with the cigarette lit: somebody who
    /// goes into Customize halfway through is holding a different-looking
    /// cigarette when they come out, and whoever is standing with them
    /// should see that. The name does not change with it - the rules pin
    /// `name` for the life of a break, and where somebody stands is derived
    /// from it.
    var design: CigDesign
    
    /// The ash, as three plain fields rather than one nested value, so a
    /// build that has never heard of them reads the rest of the document
    /// exactly as before. All absent until the first tap. See `Ash`.
    var ashTaps: Int? = nil
    var ashDrops: Int? = nil
    var ashedAt: Date? = nil
    
    /// True when this cigarette will light anybody who asks, whether or
    /// not its owner is looking.
    ///
    /// The first version of lighting whoever asks ran on the lighter's
    /// phone, and so stopped the moment that phone locked - which is what
    /// a phone does a few seconds into a break. The document is still out
    /// here for the whole five minutes, though, so the offer is written on
    /// it instead: somebody asking reads it, takes the light, and says on
    /// their ask whose it was. See `BreakAsk.giverBreakId`.
    ///
    /// Absent rather than false when it is off, and absent on every break
    /// published before 2.1, which is the same thing.
    var autoLight: Bool? = nil
}

extension BreakPresence {
    
    /// Builds the document for a break that has just started. `startedAt` is
    /// passed in rather than taken as "now" so that a break which was already
    /// running when the app relaunched is republished at its true position in
    /// the burn, not restarted.
    /// `id` is passed in when republishing a break that is already running,
    /// so the same document is overwritten rather than a second one created.
    static func starting(
        at startedAt: Date,
        id: String = UUID().uuidString,
        uid: String,
        design: CigDesign,
        shareCountry: Bool = true,
        autoLight: Bool = false
    ) -> BreakPresence {
        
        // Never the title as it stands - see `courtyardName(for:)`.
        let design = design.forCourtyard
        
        return BreakPresence(
            id: id,
            ownerHash: BreakOwner.hash(uid: uid, breakId: id),
            startedAt: startedAt,
            endsAt: startedAt.addingTimeInterval(Date.breakLength),
            name: design.title,
            country: shareCountry ? Locale.current.region?.identifier : nil,
            tzOffset: TimeZone.current.secondsFromGMT(for: startedAt),
            design: design,
            autoLight: autoLight ? true : nil
        )
    }
    
    /// The ash on the end of it, untouched if nobody has said otherwise.
    var ash: Ash {
        get { Ash(taps: ashTaps ?? 0, drops: ashDrops ?? 0, droppedAt: ashedAt) }
        set {
            ashTaps = newValue.taps
            ashDrops = newValue.drops
            ashedAt = newValue.droppedAt
        }
    }
    
    /// Whether somebody asking may simply take a light from this one: it
    /// says so, and there is enough of it left to be worth standing with.
    func lendsALight(at now: Date = .now) -> Bool {
        autoLight == true && isLive(at: now) && progress(at: now) < 0.95
    }
    
    /// 0 = just lit, 1 = gone out. The courtyard renders each cigarette at
    /// its own true burn position, which is also how you tell at a glance
    /// whether someone is good for a light or good for company.
    func progress(at now: Date = .now) -> Double {
        let total = endsAt.timeIntervalSince(startedAt)
        guard total > 0 else { return 1 }
        return min(max(now.timeIntervalSince(startedAt) / total, 0), 1)
    }
    
    func isLive(at now: Date = .now) -> Bool {
        now < endsAt
    }
    
}

// MARK: - Stand-ins

// Somebody the app made up, on this device, for this device.
//
// The courtyard was built on nobody ever being drawn who is not there, and
// after a few weeks of it being live the owner's verdict was that an honest
// courtyard is too often an empty one: a handful of people spread over a
// day rarely overlap inside five minutes. So every second or third smoke,
// if nobody real is out there, somebody walks out anyway - lit and good for
// a light, or unlit and asking for one - and the dark always holds a few
// embers.
//
// What is kept from the original rule is that a stand-in is never passed
// off as a person. They carry a flag no country has, wherever a real
// stranger would carry theirs, and that is the whole of how they are told
// apart: one sentinel in `country`, the field every way of meeting somebody
// already carries, so there is no path on which it can be dropped.
//
// Nothing about a stand-in is ever written anywhere. They exist in the
// repository's memory, nobody else's courtyard has them in it, and the
// counter that decides when one comes out is two integers in UserDefaults.
enum StandIn {

    /// "ZZ" is a user-assigned ISO 3166 code: no locale reports it, so no
    /// real device can publish it by accident.
    static let country = "ZZ"

    /// The flag of nowhere. Shown where a real stranger's flag would be.
    static let flag = "🏴"

    /// Whole hours, so a stand-in is out in somebody's morning or
    /// somebody's night like everybody else is.
    static func randomTzOffset() -> Int {
        Int.random(in: -8...10) * 3600
    }

    /// A rolled cigarette under a name nobody out there is using. Where
    /// somebody stands is derived from their name, so a stand-in who shared
    /// one would stand exactly on top of a real person.
    static func design(avoiding taken: Set<String>, hue: Double? = nil) -> CigDesign {

        var design = getRandom()

        var rolls = 0
        while taken.contains(design.title) && rolls < 20 {
            design.title = randomCigaretteName()
            rolls += 1
        }

        if let hue = hue {
            design.glow = Color(hue: hue.truncatingRemainder(dividingBy: 1), saturation: 1, brightness: 1)
        }

        return design
    }

    /// Somebody lit, who has been out here since `startedAt`.
    static func presence(
        startedAt: Date,
        design: CigDesign,
        tzOffset: Int = StandIn.randomTzOffset()
    ) -> BreakPresence {

        BreakPresence(
            id: UUID().uuidString,
            ownerHash: "",
            startedAt: startedAt,
            endsAt: startedAt.addingTimeInterval(Date.breakLength),
            name: design.title,
            country: country,
            tzOffset: tzOffset,
            design: design
        )
    }

    /// Somebody unlit, asking.
    static func ask(at createdAt: Date = .now, avoiding taken: Set<String>) -> BreakAsk {

        let design = StandIn.design(avoiding: taken)

        return BreakAsk(
            id: UUID().uuidString,
            askerHash: "",
            createdAt: createdAt,
            expiresAt: createdAt.addingTimeInterval(BreakAsk.window),
            name: design.title,
            country: country,
            tzOffset: randomTzOffset(),
            design: design,
            claimed: false,
            giverName: nil,
            giverDesign: nil,
            giverProgress: nil,
            giverCountry: nil,
            giverTzOffset: nil
        )
    }

    /// Embers: cigarettes that went out some minutes ago, each glowing a
    /// different colour. The hues are spread evenly round the wheel from a
    /// random start, so three of them can never come out as three oranges.
    static func embers(
        count: Int,
        avoiding taken: Set<String>,
        within window: TimeInterval,
        now: Date = .now
    ) -> [BreakPresence] {

        guard count > 0 else { return [] }

        var taken = taken
        let first = Double.random(in: 0..<1)

        return (0..<count).map { index in

            let design = StandIn.design(avoiding: taken, hue: first + Double(index) / Double(count))
            taken.insert(design.title)

            // Went out between two minutes and two thirds of the window
            // ago, so none of them is about to age out while being drawn.
            let endedAt = now.addingTimeInterval(-TimeInterval.random(in: 120...max(121, window * 0.66)))

            return presence(startedAt: endedAt.addingTimeInterval(-Date.breakLength), design: design)
        }
    }
}

extension CourtyardStranger {

    /// True for somebody the app made up. See `StandIn`.
    var isStandIn: Bool { country == StandIn.country }
}

/// When a stand-in comes out, and how long they take about it.
///
/// Every second or third smoke, counted from the last one a stand-in was
/// part of. The count is kept across launches, because "every few smokes"
/// that restarted with the app would mean never for anybody who opens it
/// once per cigarette - which is everybody.
///
/// The ranges are vars so a test can have a stand-in answer in milliseconds
/// and on a smoke of its choosing. Nothing in the app assigns to them.
struct StandInSchedule {

    var defaults: UserDefaults = .standard

    /// A stand-in is part of every `gap`th smoke, re-rolled each time.
    var gap: ClosedRange<Int> = 2...3

    /// The fewest embers the dark ever holds.
    var embers: ClosedRange<Int> = 2...3

    /// How long a stand-in lets your ask stand before answering it. Long
    /// enough that anybody real who is going to answer already has.
    var answerDelay: ClosedRange<TimeInterval> = 3...5

    /// How far into your cigarette a stand-in walks out and asks.
    var askDelay: ClosedRange<TimeInterval> = 15...60

    /// Whether this smoke's stand-in is already standing there lit when you
    /// look, or only turns up once something is happening.
    var comesOutEarly: () -> Bool = { Bool.random() }

    private static let sinceKey = "standIn.smokesSince"
    private static let gapKey = "standIn.gap"

    private var smokesSince: Int { defaults.integer(forKey: Self.sinceKey) }

    private var currentGap: Int {
        if let stored = defaults.object(forKey: Self.gapKey) as? Int { return stored }
        let rolled = Int.random(in: gap)
        defaults.set(rolled, forKey: Self.gapKey)
        return rolled
    }

    /// True when the smoke about to happen is one a stand-in is part of.
    var isDue: Bool { smokesSince >= currentGap - 1 }

    /// A cigarette was lit. `withStandIn` when one was part of it, which
    /// starts the count again from a freshly rolled gap.
    func smokeStarted(withStandIn: Bool) {
        if withStandIn {
            defaults.set(0, forKey: Self.sinceKey)
            defaults.set(Int.random(in: gap), forKey: Self.gapKey)
        } else {
            defaults.set(smokesSince + 1, forKey: Self.sinceKey)
        }
    }
}
