//
//  BreakCompany.swift
//  NSSB
//

// Other people, as the wrist is told about them: the one or two standing
// beside you, and the rest of the courtyard behind them.
//
// This file used to say the courtyard stayed on the phone, because there was
// no room on a watch for a room full of people. Company crossed and the
// courtyard did not. That held while the courtyard was drawn as small
// cigarettes at their own burn positions - a reading that needs pixels - and
// it stopped holding when they became dots, which do not. Both halves cross
// now, and they are still two different things: company is who is *with* you
// and is drawn beside your own cigarette, the courtyard is who is merely out
// here at the same time and is drawn behind it.
//
// So this is the whole of what crosses: who is here, what their cigarette
// looks like, when it was lit, and which side of you they are on. No country,
// no offset, no hash, no document the break outlives. The watch cannot ask
// anybody for a light and cannot stand anybody out in a courtyard, so it is
// not told anything it would need for either.
//
// Not part of NonSmokingData and never saved. Company lasts exactly as long
// as the cigarettes do and nothing about it is kept, which is the first
// principle of the whole layer - putting it in the file that gets written to
// disk and merged by `lastUpdate` would break that twice over. It also has no
// stamp of its own: there is nothing to order, because only the phone ever
// writes one of these.

import Foundation
import SwiftUI

struct BreakCompany: Codable, Equatable {

    /// At most two, because there are two sides of you to stand on.
    var beside: [Companion] = []

    /// Somebody standing with you, trimmed to what can be drawn.
    struct Companion: Codable, Equatable, Identifiable {

        /// The document that brought them here - the wait they took a chair
        /// in, or the ask they answered - and not their name, because two
        /// people can be called the same thing. The phone keys its views on
        /// this, so the watch does too.
        var id: String = ""

        /// "Charcoal Gull". Rolled from the vocabulary, never typed.
        var name: String = ""

        /// Their cigarette, so what stands beside yours is theirs rather
        /// than a second copy of your own.
        var design: CigDesign = CigDesign()

        /// When *their* cigarette was lit, which is not always when yours
        /// was. Two people who lit together share this instant exactly;
        /// somebody who came over to light you was already burning, so
        /// theirs goes out before yours does.
        ///
        /// It is also what makes a late payload harmless. A companion is
        /// drawn for as long as their own cigarette lasts and not a second
        /// longer, so an application context the watch only picks up an hour
        /// later shows nobody - rather than somebody who left an hour ago.
        var startedAt: Date = .distantPast

        /// Which side of you they are on, so the wrist and the phone agree
        /// about where somebody is standing.
        var onLeft: Bool = false
    }
}

// The watch payload, decoded field by field the way CigDesign and
// NonSmokingData are: a field that is missing or unreadable falls back to its
// default rather than failing the whole message, so a phone and a watch on
// different builds still understand each other. When adding a field, add it
// to CodingKeys and here.
extension BreakCompany {

    enum CodingKeys: String, CodingKey {
        case beside
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let arriving: [Companion]? = (try? container.decodeIfPresent([Companion].self, forKey: .beside)) ?? nil

        // Somebody with no id is not somebody: nothing can be keyed on them
        // and nothing can be drawn for them.
        self.beside = (arriving ?? []).filter { $0.id.isEmpty == false }
    }
}

extension BreakCompany.Companion {

    enum CodingKeys: String, CodingKey {
        case id, name, design, startedAt, onLeft
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func field<T: Decodable>(_ type: T.Type, _ key: CodingKeys) -> T? {
            (try? container.decodeIfPresent(type, forKey: key)) ?? nil
        }
        self.id = field(String.self, .id) ?? ""
        self.name = field(String.self, .name) ?? ""
        self.design = field(CigDesign.self, .design) ?? CigDesign()

        // No ignition instant means a cigarette that was never lit, and an
        // unlit companion is one who is already out of the frame: distantPast
        // fails `isLive` rather than drawing somebody at an unknown position.
        self.startedAt = field(Date.self, .startedAt) ?? .distantPast
        self.onLeft = field(Bool.self, .onLeft) ?? false
    }
}

// MARK: - Their own clock

extension BreakCompany.Companion {

    /// How far down their cigarette is, 0 to 1. Theirs, not yours.
    func progress(at now: Date = .now) -> Double {
        min(max(now.timeIntervalSince(startedAt) / Date.breakLength, 0), 1)
    }

    /// True while there is still a cigarette to draw.
    ///
    /// Every reader filters on this, exactly as the courtyard filters on
    /// `BreakPresence.endsAt`: a companion leaves at the right moment
    /// whether or not a fresh payload has arrived to say so.
    func isLive(at now: Date = .now) -> Bool {
        progress(at: now) < 1
    }
}

// MARK: - The wire

extension BreakCompany {

    /// Nobody. The empty payload, which is also what a phone with no
    /// courtyard connection and a watch that has heard nothing both hold.
    static let nobody = BreakCompany()

    var isEmpty: Bool { beside.isEmpty }

    /// Whoever is still burning, at their own position.
    func standing(at now: Date = .now) -> [Companion] {
        beside.filter { $0.isLive(at: now) }
    }

    /// Encoded for WatchConnectivity. Its own JSON rather than a key inside
    /// the data payload, because this is not data: it is not saved, not
    /// merged and not stamped, and the one thing it must never do is take
    /// part in the merge that decides whether a break is running.
    func payload() -> Data? {
        do {
            return try JSONEncoder().encode(self)
        } catch {
            Log.sync.error("BreakCompany - could not encode company: \(error.localizedDescription)")
            return nil
        }
    }

    init?(payload: Data) {
        do {
            self = try JSONDecoder().decode(BreakCompany.self, from: payload)
        } catch {
            Log.sync.error("BreakCompany - could not decode company: \(error.localizedDescription)")
            return nil
        }
    }
}

// MARK: - Where anybody stands

/// Anything that can be stood in a courtyard.
///
/// A spot is drawn from the name and nothing else, which is why this is the
/// whole protocol. Shared rather than phone-only because the wrist draws the
/// same courtyard from the same names: two devices that disagreed about where
/// somebody stands would be two different rooms, and the watch is meant to be
/// a glance at the one on the phone.
protocol CourtyardPlaceable {
    var name: String { get }
}

enum Courtyard {

    /// The screen the courtyard is drawn across, named so that somebody
    /// walking out of it can work out where they were standing. Your own
    /// cigarette's overlay is somewhere in the middle of this and has no
    /// other way to know it.
    static let space = "courtyard"

    /// How many live breaks to fetch, and so the most that can ever be drawn.
    ///
    /// Enough to fill a courtyard, few enough that a break is a handful of
    /// reads rather than a bill. It lives here rather than in the repository
    /// because `crowd(in:)` is capped by it: drawing more than were fetched
    /// is a promise the query cannot keep, and the two numbers going out of
    /// step is the kind of thing nobody notices until a Pro Max is quietly
    /// missing six people.
    static let fetchLimit = 20

    /// How many to draw in a courtyard this size.
    ///
    /// This was a flat fourteen, with an argument attached: a bigger screen
    /// is a bigger courtyard with the same number of people in it, because
    /// the positions are fractions of whatever they are given. That argument
    /// was written when the only courtyard was a phone's, and it does not
    /// survive a watch - fourteen on a 41mm screen is not a crowd, it is a
    /// texture.
    ///
    /// So it scales, and scales with the courtyard's *linear* size rather
    /// than its area. What runs out as the screen shrinks is the distance
    /// between dots, not the room to put them in, and distance is a length.
    /// Area would fall off twice as fast and strip a watch to one or two.
    ///
    /// The divisor is tuned to land on fourteen for the phone the courtyard
    /// was built on, so every picture already taken of it stays honest:
    /// twelve on an SE, fifteen on a Pro Max, five on a 41mm watch.
    ///
    /// The floor is four. A courtyard that can hold three people reads as a
    /// handful of stray marks rather than a place with anybody in it, and at
    /// that point the empty background is the more honest picture.
    static func crowd(in size: CGSize) -> Int {

        let span = (size.width * size.height).squareRoot()
        guard span.isFinite, span > 0 else { return 4 }

        return min(fetchLimit, max(4, Int((span / 41).rounded())))
    }

    /// The nearest `crowd(in:)` of them, and the rest left dark.
    ///
    /// Nearest rather than newest: depth is what the size on screen is drawn
    /// from, so the ones dropped are the ones that were smallest and dimmest
    /// anyway. Anything up to the cap comes back untouched and in the order
    /// it arrived, because a snapshot must not rearrange a courtyard
    /// somebody is looking at.
    ///
    /// The name is the tie-break, and it is not decoration. Depth is sixteen
    /// bits of a hash - 65,536 values - and the vocabulary makes 153,720
    /// names, so two strangers standing at exactly the same depth is not a
    /// curiosity but a certainty at some point; among twenty people it is
    /// roughly a one in three hundred night. Sorting on depth alone leaves
    /// those two in whatever order the snapshot happened to arrive in, and
    /// at the cap that decides which of them is on screen - so the courtyard
    /// would quietly swap one stranger for another between two snapshots
    /// that contained the same people. The name is stable and theirs, so it
    /// settles it the same way every time.
    static func nearest<T: CourtyardPlaceable>(of others: [T], in size: CGSize) -> [T] {

        let cap = crowd(in: size)

        guard others.count > cap else { return others }

        return others
            .sorted {
                let near = position(for: $0.name).depth
                let far = position(for: $1.name).depth
                return near == far ? $0.name < $1.name : near > far
            }
            .prefix(cap)
            .map { $0 }
    }

    /// How wide a stranger's dot is at that depth, in a courtyard this size.
    ///
    /// Proportional to the courtyard's linear size, like the cap above and
    /// for the same reason: the dots are spread by fractions of the width and
    /// height, so a dot that kept its absolute size would crowd a watch and
    /// vanish on a Pro Max. On a phone this is about four points at the back
    /// and ten at the front; on a watch, two and a half to three and a half.
    ///
    /// The floor is what a dot has to be to survive being drawn at all. Below
    /// about two points the blur that makes it an ember rather than a speck
    /// has nothing left to work with.
    static func dot(in size: CGSize, depth: Double) -> CGFloat {

        let span = (size.width * size.height).squareRoot()
        guard span.isFinite, span > 0 else { return 2.5 }

        return max(2.5, span * (0.007 + depth * 0.010))
    }

    /// Where a given break stands.
    ///
    /// Derived from the break id rather than from its position in the array,
    /// so somebody keeps their spot as other people come and go. A snapshot
    /// arriving must not make the whole courtyard rearrange itself.
    static func position(for id: String) -> (x: Double, y: Double, depth: Double) {

        var hash: UInt64 = 5381
        for byte in id.utf8 {
            hash = (hash &* 33) &+ UInt64(byte)
        }

        func slice(_ shift: UInt64) -> Double {
            Double((hash >> shift) & 0xFFFF) / Double(0xFFFF)
        }

        let depth = slice(32)

        // Pushed away from the centre column, where your own cigarette is.
        // Without this the nearest strangers stand exactly where you do.
        let raw = slice(0)
        let side: Double = raw < 0.5 ? 0 : 1
        let offset = abs(raw - 0.5) * 2
        let x = side == 0
            ? 0.06 + offset * 0.26
            : 0.68 + offset * 0.26

        // Further away sits higher up the screen.
        let y = 0.12 + slice(16) * 0.5 + (1 - depth) * 0.12

        return (x, y, depth)
    }
}

// MARK: - The courtyard, as the wrist is told about it

// The file above says the courtyard stays on the phone, "because there is no
// room on a watch for a room full of people". That was true of the courtyard
// as it was drawn then: small cigarettes, each at its own burn position, which
// is a reading that needs the pixels to be legible at all.
//
// Dots do not need them. A dot in somebody's glow colour says the one thing
// the courtyard is for - there is a person out here, and another, and nobody
// over there - at any size down to a watch face, so what could not cross
// before can cross now.
//
// What crosses is still the smallest thing that draws: a break id to key on,
// the rolled name the spot comes from, the colour of their ember, and when
// they lit. No country, no offset, no owner hash, no design. The watch cannot
// tap a stranger, cannot ask for a light and cannot stand anybody in a
// courtyard of its own, so it is told nothing it would need for any of that -
// and a payload that cannot identify anybody is one that cannot leak anybody
// either.
//
// Not part of NonSmokingData, never saved, never stamped, for the same
// reasons as the company above it: a courtyard lasts exactly as long as the
// cigarettes in it, and nothing about it is kept.

struct BreakCourtyard: Codable, Equatable {

    /// Everyone else out there, already trimmed to what the sender could see.
    var out: [Guest] = []

    /// One stranger, trimmed to what can be drawn as a dot.
    struct Guest: Codable, Equatable, Identifiable, CourtyardPlaceable {

        /// Their break, not their person - a fresh id every cigarette, so
        /// two breaks by the same stranger cannot be tied together by
        /// anybody holding two payloads. The views key on it.
        var id: String = ""

        /// "Charcoal Gull". Rolled from the vocabulary, never typed, and the
        /// only thing a spot in the courtyard is computed from - which is why
        /// it crosses even though nothing on the watch prints it.
        var name: String = ""

        /// The colour of their ember, which is the whole of what a dot is.
        var glow: CodableColor = CigDesign().glow.codable

        /// When *their* cigarette was lit, so a payload that arrives late
        /// draws the people still out there and nobody who has finished.
        var startedAt: Date = .distantPast
    }
}

// Decoded field by field, the way BreakCompany and CigDesign are: a field
// that is missing or unreadable falls back to its default rather than failing
// the whole message, so a phone and a watch on different builds still
// understand each other. When adding a field, add it to CodingKeys and here.
extension BreakCourtyard {

    enum CodingKeys: String, CodingKey {
        case out
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let arriving: [Guest]? = (try? container.decodeIfPresent([Guest].self, forKey: .out)) ?? nil

        // Somebody with no id is not somebody: nothing can be keyed on them,
        // and somebody with no name has no spot to stand in.
        self.out = (arriving ?? []).filter { $0.id.isEmpty == false && $0.name.isEmpty == false }
    }
}

extension BreakCourtyard.Guest {

    enum CodingKeys: String, CodingKey {
        case id, name, glow, startedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func field<T: Decodable>(_ type: T.Type, _ key: CodingKeys) -> T? {
            (try? container.decodeIfPresent(type, forKey: key)) ?? nil
        }
        self.id = field(String.self, .id) ?? ""
        self.name = field(String.self, .name) ?? ""
        self.glow = field(CodableColor.self, .glow) ?? CigDesign().glow.codable

        // No ignition instant means a cigarette that was never lit, and an
        // unlit stranger is already out of the frame: distantPast fails
        // `isLive` rather than drawing a dot at an unknown position.
        self.startedAt = field(Date.self, .startedAt) ?? .distantPast
    }
}

extension BreakCourtyard.Guest {

    /// How far down their cigarette is, 0 to 1. Theirs, not yours.
    ///
    /// A dot does not show this - that is the price of being legible on a
    /// watch - but liveness is computed from it, so it still has to be right.
    func progress(at now: Date = .now) -> Double {
        min(max(now.timeIntervalSince(startedAt) / Date.breakLength, 0), 1)
    }

    /// True while there is still somebody out there to draw.
    func isLive(at now: Date = .now) -> Bool {
        progress(at: now) < 1
    }
}

extension BreakCourtyard {

    /// An empty courtyard: what a watch that has heard nothing holds, and
    /// also what a phone with nobody out there sends. The two are drawn the
    /// same way on purpose - a background with no dots in it - because the
    /// difference between "nobody is out there" and "nobody has told me" is
    /// not a difference a glance at a wrist can carry.
    static let empty = BreakCourtyard()

    var isEmpty: Bool { out.isEmpty }

    /// Whoever is still burning.
    func standing(at now: Date = .now) -> [Guest] {
        out.filter { $0.isLive(at: now) }
    }

    /// Encoded for WatchConnectivity. Its own JSON rather than a key inside
    /// the data payload, because this is not data: it is not saved, not
    /// merged and not stamped, and it must never take part in the merge that
    /// decides whether a break is running.
    func payload() -> Data? {
        do {
            return try JSONEncoder().encode(self)
        } catch {
            Log.sync.error("BreakCourtyard - could not encode the courtyard: \(error.localizedDescription)")
            return nil
        }
    }

    init?(payload: Data) {
        do {
            self = try JSONDecoder().decode(BreakCourtyard.self, from: payload)
        } catch {
            Log.sync.error("BreakCourtyard - could not decode the courtyard: \(error.localizedDescription)")
            return nil
        }
    }
}
