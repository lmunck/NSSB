//
//  CourtyardView.swift
//  NSSB
//

// Layer 1: the people who are also outside right now.
//
// Their cigarettes stand behind yours, each at its own true burn position, so
// the room reads at a glance - a short cigarette is someone nearly finished,
// a long one is someone who just lit up. No chat, no names until you tap one.

import SwiftUI
import Combine

struct CourtyardView: View {
    
    let others: [BreakPresence]
    
    /// Breaks that have already ended. Drawn as what they are - cigarettes
    /// burned down to the filter, very dim - rather than dressed up as people
    /// who are still here. The courtyard is never completely dark: when
    /// fewer than two or three real ones are still warm, the rest are made
    /// up on this device. See `StandIn`.
    let echoes: [BreakPresence]
    
    /// People standing out here with an unlit cigarette, asking.
    ///
    /// Drawn last, over everyone else, because an ask is the one thing in
    /// this courtyard that wants answering.
    let asks: [BreakAsk]
    
    /// People standing out here unlit, waiting for somebody to start with.
    ///
    /// Only ever populated while you are waiting too - which is also the only
    /// time any of this is on screen before your own cigarette is lit.
    let waits: [BreakWait]
    
    /// The height of your own cigarette, which everything else is sized
    /// against so the courtyard scales with the screen.
    let referenceHeight: CGFloat
    
    /// Which sides of you are already taken.
    ///
    /// The courtyard's two columns and the two places somebody can stand
    /// beside you are the same two columns, so an unlit cigarette asking for
    /// a light was landing directly behind a companion about half the time -
    /// and something you have to aim at cannot be behind something else.
    let taken: Set<CompanionSide>
    
    /// Ticks so that an ask or a wait goes out when its own clock says so
    /// rather than when the next snapshot happens to arrive.
    ///
    /// The lit strangers no longer need it. They were small cigarettes that
    /// burned down as you watched; they are dots now, and a dot has nothing
    /// to animate - it is there while they are out there and gone when they
    /// are not.
    @State private var now: Date = .now
    private let clock = Timer.publish(every: 2, on: .main, in: .common).autoconnect()
    
    @Binding var selected: BreakPresence?
    
    /// Tapping somebody who is asking gives them a light. There is no card
    /// and no second button: you had to aim at an unlit cigarette that is
    /// visibly asking, and that is the decision made.
    let offer: (BreakAsk) -> Void
    
    /// Tapping somebody who is waiting takes the chair beside them.
    let join: (BreakWait) -> Void
    
    var body: some View {
        
        GeometryReader { geo in
            
            ZStack {
                
                ForEach(echoes) { ember in

                    let spot = Courtyard.position(for: ember.name)

                    CourtyardDot(
                        glow: ember.design.glow,
                        diameter: Courtyard.dot(in: geo.size, depth: spot.depth) * 0.7
                    )
                    .opacity(0.16)
                    .position(
                        x: geo.size.width * spot.x,
                        y: geo.size.height * spot.y
                    )
                    .allowsHitTesting(false)
                }

                ForEach(Courtyard.nearest(of: others, in: geo.size)) { other in

                    let spot = Courtyard.position(for: other.name)
                    let diameter = Courtyard.dot(in: geo.size, depth: spot.depth)

                    CourtyardDot(glow: other.design.glow, diameter: diameter)
                        // Further away is dimmer. Nobody in the background
                        // should compete with the cigarette in your hand -
                        // but they do have to read as embers rather than grey
                        // marks, so the floor is high enough to carry.
                        .opacity(0.38 + spot.depth * 0.4)
                        // A ten-point dot is not a target. The dot stays the
                        // size the courtyard needs it to be and the thing you
                        // aim at is the dark around it, which is how a
                        // distant cigarette worked too - it was never the
                        // ember you hit, it was the whole cigarette.
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                        .position(
                            x: geo.size.width * spot.x,
                            y: geo.size.height * spot.y
                        )
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                selected = (selected?.id == other.id) ? nil : other
                            }
                        }
                        .transition(.opacity)
                }
                
                // Same clock filter as the asks below, for the same
                // reason: thirty seconds is shorter than the listener's
                // lifetime, so a waiter whose owner never came back to
                // delete the document would otherwise stand there forever.
                ForEach(waits.filter { $0.isOpen(at: now) }) { wait in
                    
                    let spot = Courtyard.position(for: wait.name, avoiding: taken)
                    
                    WaitingCigaretteView(
                        wait: wait,
                        height: referenceHeight * (0.17 + spot.depth * 0.25)
                    )
                    .position(
                        x: geo.size.width * spot.x,
                        y: geo.size.height * spot.y
                    )
                    .onTapGesture { join(wait) }
                    .transition(.opacity)
                }
                
                // Filtered by the clock as well as by the query. The
                // courtyard listener's range was fixed when it attached, so
                // an ask whose owner never came back to delete it would
                // otherwise stand there asking forever; this way it goes out
                // within a tick of its eight seconds either way.
                ForEach(asks.filter { $0.isOpen(at: now) }) { ask in
                    
                    let spot = Courtyard.position(for: ask.name, avoiding: taken)
                    
                    AskingCigaretteView(
                        ask: ask,
                        height: referenceHeight * (0.17 + spot.depth * 0.25),
                        labelOnRight: spot.x < 0.5
                    )
                    .position(
                        x: geo.size.width * spot.x,
                        y: geo.size.height * spot.y
                    )
                    .onTapGesture { offer(ask) }
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.5), value: taken)
            .animation(.easeInOut(duration: 0.6), value: others.map(\.id))
            .animation(.easeInOut(duration: 0.4), value: asks.map(\.id))
            .animation(.easeInOut(duration: 0.5), value: waits.map(\.id))
        }
        .allowsHitTesting(true)
        .onReceive(clock) { now = $0 }
    }
    
}

/// Somebody standing out here with an unlit cigarette.
///
/// A dark cigarette in a dark courtyard is almost nothing to look at, which
/// is the problem: it has eight seconds to be noticed. So it breathes - a
/// halo in their own accent colour, widening and fading, the way you notice
/// somebody shifting their weight across a car park rather than the way you
/// notice an alarm.
///
/// Nothing warm anywhere near the tip. Their cigarette is not lit, and the
/// whole point of the next few seconds is that it could be.
struct AskingCigaretteView: View {
    
    let ask: BreakAsk
    let height: CGFloat
    
    /// Which way the words go. They sit on the side facing the middle of the
    /// screen, because the courtyard's edges are only a few points from
    /// somebody's cigarette and a label there would be cut off.
    var labelOnRight: Bool = true
    
    @State private var breath: Double = 0
    
    /// Runs down with the ask itself, so the halo is at its most visible the
    /// moment the question is asked and has almost nothing left by the time
    /// it goes unanswered. Driven by the document's own expiresAt rather than
    /// by a timer, so it is honest about how long is actually left.
    @State private var left: Double = 1
    
    var body: some View {
        
        ZStack {
            
            Circle()
                .fill(
                    RadialGradient(
                        colors: [ask.design.background.opacity(0.5), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: height * 0.42
                    )
                )
                .frame(width: height * 0.9, height: height * 0.9)
                .scaleEffect(0.8 + breath * 0.35)
                .opacity((0.45 + breath * 0.55) * left)
                .blur(radius: height * 0.05)
            
            DistantCigaretteView(
                design: ask.design,
                progress: 0,
                height: height,
                lit: false
            )
            // Dimmer than a lit stranger, because there is no ember to carry
            // it - but never so dim that it is a smudge.
            .opacity(0.45 + 0.3 * left)
            
            // What it is. A dark cigarette breathing in the dark is easy to
            // take for decoration, and nothing said it could be tapped.
            Text("got a light?")
                .font(.caption2)
                .foregroundStyle(.white)
                .fixedSize()
                .frame(width: 80, alignment: labelOnRight ? .leading : .trailing)
                .offset(
                    x: (labelOnRight ? 1 : -1) * (height * ask.design.widthPercentage / 2 + 8 + 40),
                    y: -height / 2 + 12
                )
                .opacity(0.55 + 0.35 * left)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                breath = 1
            }
            withAnimation(.easeIn(duration: max(ask.expiresAt.timeIntervalSinceNow, 0.2))) {
                left = 0
            }
        }
    }
}

/// Somebody standing out here unlit, waiting for company.
///
/// Deliberately not the asking cigarette. An ask has eight seconds and wants
/// something, so it breathes and has to be noticed. Waiting is not urgent and
/// is not a request - it is somebody leaning on a wall - so this one holds
/// still. A single soft aura, no pulse, and a slow fade as the thirty seconds
/// go, which is the only thing about it that moves.
///
/// Nothing warm near the tip on either of them. Both cigarettes are unlit,
/// and in this one's case that is the whole invitation: it could be lit at the
/// same moment as yours.
struct WaitingCigaretteView: View {
    
    let wait: BreakWait
    let height: CGFloat
    
    @State private var left: Double = 1
    
    var body: some View {
        
        ZStack {
            
            Circle()
                .fill(
                    RadialGradient(
                        colors: [wait.design.background.opacity(0.32), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: height * 0.5
                    )
                )
                .frame(width: height, height: height)
                .opacity(0.35 + 0.35 * left)
                .blur(radius: height * 0.06)
            
            DistantCigaretteView(
                design: wait.design,
                progress: 0,
                height: height,
                lit: false
            )
            .opacity(0.42 + 0.3 * left)
        }
        .onAppear {
            // Driven by the document's own expiresAt, so it is honest about
            // how much of the wait is left even if this device saw it late.
            withAnimation(.easeInOut(duration: max(wait.expiresAt.timeIntervalSinceNow, 0.2))) {
                left = 0
            }
        }
    }
}

// The courtyard's geometry - where anybody stands, how many of them, and how
// big a dot is at that distance - moved to Shared/Models/BreakCompany.swift
// when the watch started drawing the same room. What is left here is the one
// part of it that cannot: it depends on CompanionSide, which is a phone's
// idea, because only a phone has anybody standing beside you to avoid.
extension Courtyard {

    /// The same spot, kept clear of whoever is already standing beside you.
    ///
    /// If their own side is taken they come out on the other one. If both are
    /// taken they come out at the very edge, where the only thing behind them
    /// is the dark. Nobody is ever drawn behind somebody else, which for an
    /// unlit cigarette that has eight seconds to be noticed and tapped is not
    /// a nicety.
    static func position(for id: String,
                         avoiding taken: Set<CompanionSide>) -> (x: Double, y: Double, depth: Double) {
        
        var spot = position(for: id)
        guard taken.isEmpty == false else { return spot }
        
        let side: CompanionSide = spot.x < 0.5 ? .left : .right
        guard taken.contains(side) else { return spot }
        
        guard taken.contains(side.opposite) else {
            // Mirrored rather than nudged, so they land in the other column
            // at the same distance out - the courtyard keeps its shape.
            spot.x = 1 - spot.x
            return spot
        }
        
        spot.x = side == .left ? 0.035 : 0.965
        return spot
    }
}

/// What you learn by tapping a stranger's cigarette.
///
/// Name, where they are to the nearest country, and what time it is there.
/// Not their city, not their distance, not how many breaks they have taken -
/// and there is nothing here to tap through to. You can recognise someone
/// without being able to reach them.
struct CourtyardDetailView: View {
    
    let presence: BreakPresence
    
    var body: some View {
        
        VStack(spacing: 2) {
            
            // Only a name this app could have rolled is ever printed. The
            // rules cap a name's length and cannot check its words, and the
            // API key ships inside the binary, so a document written by
            // something other than this app can carry any thirty-two
            // characters it likes. It still gets its dot. It does not get
            // to put words on a stranger's screen.
            if cigNameParts(presence.name) != nil {
                Text(presence.name)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            
            HStack(spacing: 6) {
                if let flag = presence.flag {
                    Text(flag)
                }
                DaylightView(daylight: presence.daylight())
            }
            .font(.footnote)
            .foregroundStyle(.gray)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(.black.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
    }
}

extension CourtyardStranger {
    
    /// A flag from the region code, never from GPS. Nil when they chose not
    /// to say, or when the code is not a region we can render.
    var flag: String? {
        
        // Somebody the app made up says so, in the place a real stranger
        // says where they are. See `StandIn`.
        if isStandIn { return StandIn.flag }
        
        guard let country = country, country.count == 2 else { return nil }
        
        let base: UInt32 = 127397
        var scalars = String.UnicodeScalarView()
        for ch in country.uppercased().unicodeScalars {
            guard let scalar = UnicodeScalar(base + ch.value) else { return nil }
            scalars.append(scalar)
        }
        
        return String(scalars)
    }
}

/// Where somebody is in their own day, as one small symbol.
///
/// Sits where their clock used to. A time of day gets read against your own
/// and, next to a cigarette already counting down, looked like a second
/// timer. A sun or a moon is the part you actually wanted: somebody is out
/// here in the dark, or on their lunch, or before work.
struct DaylightView: View {
    
    let daylight: Daylight
    
    var body: some View {
        Image(systemName: daylight.symbol)
            .symbolRenderingMode(.hierarchical)
            .accessibilityLabel(daylight.spoken)
    }
}
