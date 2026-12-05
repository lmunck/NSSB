//
//  CourtyardTests.swift
//  NSSBTests
//

// Where people stand. The positions are derived from the break id rather than
// from array order, because a snapshot arriving must not make the whole
// courtyard rearrange itself while someone is looking at it.

import XCTest
import SwiftUI
@testable import NSSB

final class CourtyardTests: XCTestCase {
    
    // MARK: Keeping out of the way of whoever is already with you
    
    /// The two places somebody can stand beside you and the courtyard's two
    /// columns are the same two columns, so an unlit cigarette asking for a
    /// light was coming out directly behind a companion about half the time.
    /// Something you have to find and tap in eight seconds cannot be behind
    /// something else.
    
    func testAnEmptyCourtyardChangesNobodysSpot() {
        
        for i in 0..<40 {
            let name = "Papery Kestrel \(i)"
            let plain = Courtyard.position(for: name)
            let avoiding = Courtyard.position(for: name, avoiding: [])
            
            XCTAssertEqual(plain.x, avoiding.x)
            XCTAssertEqual(plain.y, avoiding.y)
            XCTAssertEqual(plain.depth, avoiding.depth)
        }
    }
    
    func testSomebodyComesOutOnTheFreeSide() {
        
        for i in 0..<40 {
            
            let name = "Quiet Finch \(i)"
            let natural = Courtyard.position(for: name)
            let side: CompanionSide = natural.x < 0.5 ? .left : .right
            
            let moved = Courtyard.position(for: name, avoiding: [side])
            XCTAssertEqual(moved.x > 0.5, side == .left,
                           "\(name) stayed on a side that was taken")
            
            let stayed = Courtyard.position(for: name, avoiding: [side.opposite])
            XCTAssertEqual(stayed.x, natural.x,
                           "\(name) moved out of a column nobody was standing in")
        }
    }
    
    func testWithBothSidesTakenTheyComeOutAtTheEdge() {
        
        for i in 0..<40 {
            
            let name = "Brass Kestrel \(i)"
            let edge = Courtyard.position(for: name, avoiding: [.left, .right])
            
            // Outside both columns, which start at 0.06 and end at 0.94.
            XCTAssertTrue(edge.x < 0.06 || edge.x > 0.94,
                          "\(name) came out at \(edge.x), still in front of somebody")
            XCTAssertTrue(edge.x > 0 && edge.x < 1, "\(name) came out off the screen")
        }
    }
    
    /// Dodging must not become a second kind of randomness: the same person,
    /// in the same courtyard, stands in the same place.
    func testDodgingIsStillDeterministic() {
        
        let a = Courtyard.position(for: "Hollow Lantern", avoiding: [.left])
        let b = Courtyard.position(for: "Hollow Lantern", avoiding: [.left])
        
        XCTAssertEqual(a.x, b.x)
        XCTAssertEqual(a.y, b.y)
        XCTAssertEqual(a.depth, b.depth)
    }
    
    /// Which side of you somebody ends up on and which column they come out
    /// of are two answers to one question, so they have to come from the
    /// same place. They did not: the side was hashed from the name and the
    /// spot from the document id, so somebody standing on your right walked
    /// across you to stand on your left.
    func testWhereTheyStandAndWhereTheyStoodAgree() {
        
        for i in 0..<40 {
            let name = "Papery Kestrel \(i)"
            let spot = Courtyard.position(for: name)
            let side = Companion.naturalSide(for: name)
            
            XCTAssertEqual(side, spot.x < 0.5 ? .left : .right,
                           "\(name) comes from one side and stands on the other")
        }
    }
    
    func testAPositionIsStableForTheSameBreak() {
        let a = Courtyard.position(for: "break-abc")
        let b = Courtyard.position(for: "break-abc")
        
        XCTAssertEqual(a.x, b.x)
        XCTAssertEqual(a.y, b.y)
        XCTAssertEqual(a.depth, b.depth)
    }
    
    func testDifferentBreaksGetDifferentPositions() {
        let positions = (0..<40).map { Courtyard.position(for: "break-\($0)") }
        let distinct = Set(positions.map { "\($0.x)-\($0.y)" })
        
        XCTAssertGreaterThan(distinct.count, 30, "too many people standing in the same spot")
    }
    
    func testEveryoneStaysOnScreen() {
        for i in 0..<500 {
            let p = Courtyard.position(for: UUID().uuidString + "\(i)")
            XCTAssertTrue((0...1).contains(p.x), "x off screen: \(p.x)")
            XCTAssertTrue((0...1).contains(p.y), "y off screen: \(p.y)")
            XCTAssertTrue((0...1).contains(p.depth))
        }
    }
    
    /// Your own cigarette stands in the centre column. Nobody else should.
    func testNobodyStandsWhereYouDo() {
        for i in 0..<500 {
            let x = Courtyard.position(for: UUID().uuidString + "\(i)").x
            XCTAssertFalse((0.36...0.64).contains(x), "a stranger is standing on top of you at \(x)")
        }
    }
    
    func testNobodyStandsOnTheScoreRow() {
        for i in 0..<500 {
            let y = Courtyard.position(for: UUID().uuidString + "\(i)").y
            XCTAssertLessThan(y, 0.8, "a cigarette is drawn over the numbers")
        }
    }
    
    // MARK: A busy night
    
    // The one thing about the courtyard that cannot be seen with one device
    // and one real project: what happens when the place fills up. Checked
    // here against `Courtyard.nearest`, which is the function the views call,
    // and photographed by `RenderTests.testRenderTheCourtyard`.
    //
    // Every one of these takes a screen size now. The cap used to be a flat
    // fourteen; it scales, because the same courtyard is drawn on a wrist.
    
    /// The screens the courtyard actually gets drawn on.
    private let phone = CGSize(width: 393, height: 852)      // iPhone 15 Pro
    private let smallPhone = CGSize(width: 375, height: 667)  // SE
    private let bigPhone = CGSize(width: 430, height: 932)    // Pro Max
    private let watch = CGSize(width: 176, height: 215)       // 45mm
    private let smallWatch = CGSize(width: 162, height: 197)  // 40mm
    
    func testAnEmptyCourtyardDrawsNobody() {
        let nobody = [BreakPresence]()
        XCTAssertTrue(Courtyard.nearest(of: nobody, in: phone).isEmpty)
        XCTAssertTrue(Courtyard.nearest(of: nobody, in: watch).isEmpty,
                      "an empty courtyard is an empty courtyard on any screen")
    }
    
    func testAQuietCourtyardIsDrawnWholeAndInOrder() {
        
        let few = strangers(4)
        let drawn = Courtyard.nearest(of: few, in: phone)
        
        XCTAssertEqual(drawn.count, 4, "nobody should be dropped below the cap")
        XCTAssertEqual(drawn.map(\.name), few.map(\.name),
                       "a snapshot must not rearrange a courtyard somebody is looking at")
    }
    
    /// The phone's cap is still fourteen, which is not a coincidence: the
    /// divisor was tuned to land there, so that every picture already taken
    /// of a phone courtyard stays honest.
    func testAPhoneCourtyardIsStillFullAtFourteen() {
        
        XCTAssertEqual(Courtyard.crowd(in: phone), 14)
        
        XCTAssertEqual(Courtyard.nearest(of: strangers(14), in: phone).count, 14)
        XCTAssertEqual(Courtyard.nearest(of: strangers(15), in: phone).count, 14)
        XCTAssertEqual(Courtyard.nearest(of: strangers(20), in: phone).count, 14,
                       "twenty is what the query asks for, so this is the real ceiling")
        XCTAssertEqual(Courtyard.nearest(of: strangers(40), in: phone).count, 14)
    }
    
    /// A bigger courtyard holds more people, and a wrist holds a handful.
    ///
    /// Ordered rather than exact, apart from the phone above: the numbers
    /// themselves are a tuning decision and will move, but a watch showing
    /// more dots than a Pro Max would mean the formula had been wired up
    /// backwards.
    func testTheCapScalesWithTheScreen() {
        
        XCTAssertLessThan(Courtyard.crowd(in: smallWatch), Courtyard.crowd(in: watch))
        XCTAssertLessThan(Courtyard.crowd(in: watch), Courtyard.crowd(in: smallPhone))
        XCTAssertLessThan(Courtyard.crowd(in: smallPhone), Courtyard.crowd(in: phone))
        XCTAssertLessThan(Courtyard.crowd(in: phone), Courtyard.crowd(in: bigPhone))
        
        // A watch is a courtyard with a few people in it, not a texture.
        XCTAssertGreaterThanOrEqual(Courtyard.crowd(in: watch), 4)
        XCTAssertLessThanOrEqual(Courtyard.crowd(in: watch), 8)
    }
    
    /// Drawing more people than were ever fetched is a promise the query
    /// cannot keep, so the cap is bounded by the fetch limit however big the
    /// screen gets - including the sizes SwiftUI hands a view before it has
    /// been laid out.
    func testTheCapStaysInsideWhatWasFetched() {
        
        for size in [phone, watch, CGSize(width: 2000, height: 3000), CGSize(width: 100_000, height: 100_000)] {
            XCTAssertLessThanOrEqual(Courtyard.crowd(in: size), Courtyard.fetchLimit,
                                     "\(size) would draw people the query never asked for")
        }
        
        for size in [CGSize.zero, CGSize(width: 0, height: 800), CGSize(width: -10, height: -10)] {
            XCTAssertGreaterThanOrEqual(Courtyard.crowd(in: size), 4,
                                        "a courtyard with no size yet must not divide by nothing")
            XCTAssertLessThanOrEqual(Courtyard.crowd(in: size), Courtyard.fetchLimit)
        }
    }
    
    /// A dot is bigger the nearer it stands, scales with the screen, and
    /// never shrinks below what a blurred ember needs to read as one.
    func testADotIsBiggerNearerAndNeverVanishes() {
        
        XCTAssertLessThan(Courtyard.dot(in: phone, depth: 0), Courtyard.dot(in: phone, depth: 1))
        XCTAssertLessThan(Courtyard.dot(in: watch, depth: 1), Courtyard.dot(in: phone, depth: 1),
                          "a dot on a wrist should not be the size of one on a phone")
        
        for size in [phone, watch, smallWatch, CGSize.zero] {
            for depth in [0.0, 0.5, 1.0] {
                XCTAssertGreaterThanOrEqual(Courtyard.dot(in: size, depth: depth), 2.5)
            }
        }
    }
    
    /// Nearest, not newest. Depth is what size on screen is drawn from, so
    /// the ones dropped have to be the ones that were smallest and dimmest.
    func testTheOnesKeptAreTheNearest() {
        
        let many = strangers(40)
        let drawn = Courtyard.nearest(of: many, in: phone)
        
        let kept = Set(drawn.map(\.name))
        let dropped = many.filter { kept.contains($0.name) == false }
        
        let nearestDropped = dropped.map { Courtyard.position(for: $0.name).depth }.max() ?? 0
        let furthestKept = drawn.map { Courtyard.position(for: $0.name).depth }.min() ?? 1
        
        XCTAssertGreaterThanOrEqual(furthestKept, nearestDropped,
                                    "somebody further away was drawn instead of somebody nearer")
    }
    
    /// Twice the same crowd, twice the same fourteen, whatever order they
    /// arrive in. A listener firing again with the same people must not swap
    /// who is on screen, or the courtyard reshuffles itself while somebody
    /// is looking at it.
    func testWhoIsDrawnDoesNotDependOnTheOrderTheyArrived() {
        
        let many = strangers(40)
        
        XCTAssertEqual(Courtyard.nearest(of: many, in: phone).map(\.name),
                       Courtyard.nearest(of: many.reversed(), in: phone).map(\.name),
                       "the same crowd should put the same people on screen")
    }
    
    /// The same, with the tie that makes it hard.
    ///
    /// Depth is sixteen bits of a hash and the vocabulary makes 153,720
    /// names, so two strangers at exactly the same depth is a matter of time
    /// rather than of luck. Sorting on depth alone leaves those two in
    /// snapshot order, and at the cap that decides which of them is drawn -
    /// so this used to come back with a different fourteen each way round.
    ///
    /// These names collide on purpose: same length, differing only in the
    /// last character, which leaves the top bits of the hash untouched and
    /// lands all forty on two depths.
    func testATieIsSettledTheSameWayEveryTime() {
        
        let twins = sameDepth(40)
        
        let depths = Set(twins.map { Courtyard.position(for: $0.name).depth })
        XCTAssertLessThan(depths.count, 5, "these names are supposed to collide, or the test proves nothing")
        
        XCTAssertEqual(Courtyard.nearest(of: twins, in: phone).map(\.name),
                       Courtyard.nearest(of: twins.reversed(), in: phone).map(\.name),
                       "a tie on depth is being settled by the order the snapshot arrived in")
    }
    
    /// Names in the shape the app actually rolls - an adjective and a noun,
    /// varying from the first character - so they stand at forty different
    /// depths. A position is derived from the name, so two strangers called
    /// the same thing would stand in exactly the same spot.
    private func strangers(_ count: Int) -> [BreakPresence] {
        
        let adjectives = ["Charcoal", "Paper", "Hollow", "Quiet", "Amber", "Bitter", "Copper",
                          "Dimmed", "Ember", "Faded", "Greyed", "Hazy", "Idle", "Jetted",
                          "Kindled", "Lowered", "Muted", "Narrow", "Oaken", "Pale", "Quick",
                          "Rusted", "Slate", "Tanned", "Umber", "Veiled", "Worn", "Xeric",
                          "Yellow", "Zinc"]
        let nouns = ["Gull", "Kestrel", "Lantern", "Sparrow"]
        
        return (0..<count).map { index in
            let name = "\(adjectives[index % adjectives.count]) \(nouns[(index / adjectives.count) % nouns.count])"
            return presence(named: name, id: "break-\(index)")
        }
    }
    
    /// Forty strangers on two depths, for the tie-break.
    private func sameDepth(_ count: Int) -> [BreakPresence] {
        (0..<count).map { presence(named: "Stranger \($0)", id: "break-\($0)") }
    }
    
    private func presence(named name: String, id: String) -> BreakPresence {
        BreakPresence(
            id: id,
            ownerHash: "hash-" + id,
            startedAt: .now,
            endsAt: Date.now.addingTimeInterval(300),
            name: name,
            country: "DK",
            tzOffset: 0,
            design: CigDesign()
        )
    }
    
    // MARK: Flags
    
    func testFlagComesFromTheRegionCode() {
        XCTAssertEqual(presence(country: "DK").flag, "🇩🇰")
        XCTAssertEqual(presence(country: "pt").flag, "🇵🇹", "lowercase should still work")
        XCTAssertEqual(presence(country: "JP").flag, "🇯🇵")
    }
    
    func testNoFlagWhenTheCountryIsWithheldOrNonsense() {
        XCTAssertNil(presence(country: nil).flag)
        XCTAssertNil(presence(country: "").flag)
        XCTAssertNil(presence(country: "DNK").flag, "three letters is not a region code")
    }
    
    private func presence(country: String?) -> BreakPresence {
        BreakPresence(
            id: "x", ownerHash: "h", startedAt: .now,
            endsAt: Date.now.addingTimeInterval(300),
            name: "Hollow Lantern", country: country, tzOffset: 0,
            design: CigDesign()
        )
    }

    // MARK: What the courtyard is, said once

    /// `IntroductionView` reads `beats[beat]` by index and lights the
    /// progress mark whose `id` matches that index, so an id that is not its
    /// own position shows the wrong card as current - which is the kind of
    /// thing nobody notices until a card is inserted in the middle.
    func testEveryBeatKnowsItsOwnPosition() {
        for (index, beat) in CourtyardIntroduction.beats.enumerated() {
            XCTAssertEqual(beat.id, index, "beat \(index) is numbered \(beat.id)")
        }
    }

    /// Four cards, each with something on it. The count is asserted because
    /// the view draws one progress mark per beat and the row has room for a
    /// handful, not for a chapter list.
    func testTheIntroductionIsFourCardsWithWordsOnThem() {

        XCTAssertEqual(CourtyardIntroduction.beats.count, 4)

        for beat in CourtyardIntroduction.beats {
            XCTAssertFalse(beat.title.isEmpty, "beat \(beat.id) has no title")
            XCTAssertFalse(beat.body.isEmpty, "beat \(beat.id) has no body")

            // A card, not a page. The body sits between two spacers at
            // .callout on the narrowest phone this ships to, and somewhere
            // past this it stops being something anybody reads before
            // tapping on.
            XCTAssertLessThanOrEqual(
                beat.body.count, 320,
                "beat \(beat.id) is \(beat.body.count) characters, which is a panel rather than a card"
            )
        }
    }

    /// The last card is the way out, so its label has to say what happens
    /// rather than offer another one of itself.
    func testTheLastCardDoesNotSayNext() {
        XCTAssertFalse(CourtyardIntroduction.finish.isEmpty)
        XCTAssertNotEqual(CourtyardIntroduction.finish, "next")
    }

    // MARK: What crosses to the wrist

    // The courtyard on a watch is the phone's courtyard, relayed: the watch
    // cannot reach Firestore and is never meant to. So the payload is the
    // whole of the feature over there, and these are the two things that
    // have to hold - it survives the trip, and it is honest about time.

    func testTheCrowdSurvivesTheTripToTheWrist() throws {

        let sent = BreakCourtyard(out: [
            BreakCourtyard.Guest(id: "break-1", name: "Charcoal Gull",
                                 glow: Color(hue: 0.04, saturation: 1, brightness: 1).codable,
                                 startedAt: Date(timeIntervalSince1970: 1_700_000_000)),
            BreakCourtyard.Guest(id: "break-2", name: "Papery Kestrel",
                                 glow: Color(hue: 0.55, saturation: 0.8, brightness: 1).codable,
                                 startedAt: Date(timeIntervalSince1970: 1_700_000_100)),
        ])

        let payload = try XCTUnwrap(sent.payload())
        let arrived = try XCTUnwrap(BreakCourtyard(payload: payload))

        XCTAssertEqual(arrived, sent, "the wrist is drawing a different courtyard from the phone's")
    }

    /// A field the sender did not write falls back rather than failing the
    /// whole message, so a phone and a watch on different builds still
    /// understand each other - the rule the rest of the wire follows.
    func testAGuestWithMissingFieldsStillArrives() throws {

        let json = Data("""
        {"out":[{"id":"break-1","name":"Charcoal Gull"},
                {"id":"break-2","name":"Papery Kestrel","startedAt":1234},
                {"name":"Nameless Nobody"},
                {"id":"break-4"}]}
        """.utf8)

        let arrived = try XCTUnwrap(BreakCourtyard(payload: json))

        // Two of the four are drawable. One has no id to key on, one has no
        // name and so no spot to stand in.
        XCTAssertEqual(arrived.out.count, 2)
        XCTAssertEqual(arrived.out.map(\.name), ["Charcoal Gull", "Papery Kestrel"])

        // No ignition instant means a cigarette that was never lit, which
        // fails isLive rather than drawing somebody at an unknown position.
        XCTAssertEqual(arrived.out[0].startedAt, .distantPast)
        XCTAssertFalse(arrived.out[0].isLive())
    }

    /// The thing that makes a queued payload safe to deliver late.
    ///
    /// A watch raised an hour after the phone spoke must draw nobody rather
    /// than a courtyard full of people who went back inside. Every guest
    /// carries their own ignition instant and the view filters on it, so
    /// this holds without the watch knowing how old the message is.
    func testALatePayloadDrawsNobody() {

        let now = Date.now

        let courtyard = BreakCourtyard(out: [
            BreakCourtyard.Guest(id: "fresh", name: "Charcoal Gull",
                                 startedAt: now.addingTimeInterval(-10)),
            BreakCourtyard.Guest(id: "nearly", name: "Papery Kestrel",
                                 startedAt: now.addingTimeInterval(-(Date.breakLength - 10))),
            BreakCourtyard.Guest(id: "finished", name: "Hollow Lantern",
                                 startedAt: now.addingTimeInterval(-(Date.breakLength + 1))),
            BreakCourtyard.Guest(id: "ancient", name: "Quiet Finch",
                                 startedAt: now.addingTimeInterval(-3600)),
        ])

        XCTAssertEqual(courtyard.standing(at: now).map(\.id), ["fresh", "nearly"])

        // An hour on, with no fresh payload, the same courtyard is empty.
        XCTAssertTrue(courtyard.standing(at: now.addingTimeInterval(3600)).isEmpty,
                      "a stale payload is drawing people who have gone in")
    }

    /// The wrist stands people where the phone stands them.
    ///
    /// Both sides compute a spot from the rolled name through the same
    /// shared function, which is the only reason a glance at the watch is a
    /// glance at the room on the phone rather than a second, different room.
    func testTheWristStandsPeopleWhereThePhoneDoes() {

        let presence = presence(named: "Charcoal Gull", id: "break-1")
        let guest = BreakCourtyard.Guest(id: "break-1", name: "Charcoal Gull", startedAt: .now)

        let onPhone = Courtyard.position(for: presence.name)
        let onWrist = Courtyard.position(for: guest.name)

        XCTAssertEqual(onPhone.x, onWrist.x)
        XCTAssertEqual(onPhone.y, onWrist.y)
        XCTAssertEqual(onPhone.depth, onWrist.depth)
    }

}
