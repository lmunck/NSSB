//
//  BreakAsk.swift
//  NSSB
//

// "Got a light?"
//
// Addressed to the whole courtyard, never to a person. That is not politeness
// for its own sake - it is what makes the feature work at all. Tapping one
// stranger creates declining, and a declined ask is a wound at both ends.
//
// This used to go on to say that nothing made up would ever answer one,
// because manufacturing a gift is another thing than manufacturing presence.
// That held until 2026-12-20, when the owner decided an ask that nobody is
// there to answer was the worse outcome: every few smokes a stand-in does
// answer, and says that it is one. See `StandIn` in BreakPresence.swift.
//
// So the ask goes out, anyone lit can answer, the first one wins, and after
// eight seconds you light your own - which is what happens most times in real
// life anyway.

import Foundation

struct BreakAsk: Codable, Equatable, Identifiable, CourtyardStranger {
    
    let id: String
    
    /// sha256(uid + askId). Same reasoning as BreakPresence.ownerHash: the
    /// rules can verify it, nobody else can link two asks with it.
    let askerHash: String
    
    let createdAt: Date
    
    /// createdAt + BreakAsk.window.
    let expiresAt: Date
    
    /// The asker, so their unlit cigarette can be drawn in the courtyard.
    let name: String
    let country: String?
    let tzOffset: Int
    let design: CigDesign
    
    /// False until somebody offers. The rules permit exactly one transition
    /// to true, so the race is settled by the server rather than the client.
    var claimed: Bool
    
    /// Who answered. Nil until claimed.
    var giverName: String?
    var giverDesign: CigDesign?
    
    /// How far through their own cigarette the giver was when they offered.
    ///
    /// Kept so the handoff can show the truth: being lit by someone almost
    /// finished looks different from being lit by someone who just started,
    /// and it should.
    var giverProgress: Double?

    /// Where the giver is, on the same terms as everybody else: a country at
    /// most, and only if they chose to say. Carried because somebody who
    /// lights you now stays and smokes with you, so the line naming them
    /// shows a flag and their local clock exactly as the courtyard does.
    var giverCountry: String?
    var giverTzOffset: Int?
    
    /// The break the light came from, when the asker took it rather than
    /// being handed it.
    ///
    /// A cigarette can say it lights anybody who asks
    /// (`BreakPresence.autoLight`), and its owner's phone is usually locked
    /// by the time anybody does. So the asker answers their own ask in that
    /// cigarette's name - the rules allow it for a break that is lit and
    /// says so, and for nothing else - and leaves the ask standing instead
    /// of deleting it, because this field is how the lighter finds out:
    /// they look for asks that name their break when they next look at all.
    ///
    /// Nil on an ask somebody answered by hand, which is deleted the moment
    /// it is answered and has nobody left to tell.
    var giverBreakId: String? = nil
    
    /// When the light was taken, so the lighter coming back a minute later
    /// draws the asker's cigarette a minute burnt rather than fresh.
    var claimedAt: Date? = nil
}

extension BreakAsk {
    
    /// Eight seconds. Long enough to be answered, short enough that an
    /// unanswered ask is not left hanging in anyone's courtyard.
    ///
    /// A var only so that the state machine's eight seconds can be tested
    /// without a test spending eight seconds, which is the same reason
    /// `Date.breakLength` is one. Nothing in the app assigns to it.
    static var window: TimeInterval = 8
    
    static func opening(
        at createdAt: Date = .now,
        id: String = UUID().uuidString,
        uid: String,
        design: CigDesign,
        shareCountry: Bool = true
    ) -> BreakAsk {
        
        // Never the title as it stands - see `courtyardName(for:)`.
        let design = design.forCourtyard
        
        return BreakAsk(
            id: id,
            askerHash: BreakOwner.hash(uid: uid, breakId: id),
            createdAt: createdAt,
            expiresAt: createdAt.addingTimeInterval(window),
            name: design.title,
            country: shareCountry ? Locale.current.region?.identifier : nil,
            tzOffset: TimeZone.current.secondsFromGMT(for: createdAt),
            design: design,
            claimed: false,
            giverName: nil,
            giverDesign: nil,
            giverProgress: nil,
            giverCountry: nil,
            giverTzOffset: nil
        )
    }
    
    func isOpen(at now: Date = .now) -> Bool {
        claimed == false && now < expiresAt
    }
    
    /// 0 at the moment of asking, 1 when it times out - drives the pulse on
    /// the dark cigarette standing in everyone's courtyard.
    func progress(at now: Date = .now) -> Double {
        let total = expiresAt.timeIntervalSince(createdAt)
        guard total > 0 else { return 1 }
        return min(max(now.timeIntervalSince(createdAt) / total, 0), 1)
    }
}

// MARK: - What the asker is waiting for

/// Who gave you the light.
///
/// Carries their burn position on purpose. Being lit by somebody almost
/// finished should not look the same as being lit by somebody who just
/// started, and the handoff draws it.
struct AskGiver: Equatable {
    
    /// The ask they answered, which is the only thing about this encounter
    /// that is certainly one of a kind. Names are two words out of a hat and
    /// two people can draw the same one - the same person coming out twice
    /// certainly will.
    let id: String
    
    let name: String
    let design: CigDesign
    let progress: Double
    let country: String?
    let tzOffset: Int

    init?(_ ask: BreakAsk) {
        guard let name = ask.giverName, name.isEmpty == false else { return nil }
        self.id = ask.id
        self.name = name
        self.design = ask.giverDesign ?? CigDesign()
        self.progress = ask.giverProgress ?? 0
        self.country = ask.giverCountry
        self.tzOffset = ask.giverTzOffset ?? 0
    }
}

/// The whole life of an ask, on the asking side.
///
/// It only ever moves forward. There is no state for being refused, because
/// nobody can refuse: an ask is addressed to the courtyard, and silence is
/// the only no. That is the point - after eight seconds of silence you light
/// your own, which is what happens most times in real life anyway.
enum AskState: Equatable {
    
    case idle
    
    /// Your dark cigarette is standing in everyone else's courtyard.
    case asking(BreakAsk)
    
    /// Somebody answered. The tips are touching.
    case lit(by: AskGiver)
    
    /// Over. Nil when nobody came and you lit your own.
    case done(givenBy: AskGiver?)
    
    var isAsking: Bool {
        if case .asking = self { return true }
        return false
    }
    
    /// The ask itself, while it is still out there.
    var openAsk: BreakAsk? {
        if case .asking(let ask) = self { return ask }
        return nil
    }
}
