//
//  CigaretteAshView.swift
//  NSSB
//
//  Created by Anders Munck on 25/06/2024.
//

import SwiftUI

struct CigaretteAshView: View {
    
    let design:CigDesign
    let height:CGFloat
    let width:CGFloat
    
    @State private var blurRadius:CGFloat = 8
    
    var body: some View {
        ZStack {
            
            Rectangle()
                .fill(design.glow.opacity(0.8))
                .blur(radius: blurRadius)
                .onAppear {
                    withAnimation(.easeInOut(duration: 3).repeatForever()) {
                        blurRadius = 14
                    }
                }
            
            Rectangle()
                .fill(design.glow.opacity(0.5))
                .blur(radius: 14)
            
            Rectangle()
                .fill(LinearGradient(gradient: Gradient(colors: design.ashArray), startPoint: .leading, endPoint: .trailing))
                .cornerRadius(width/7, corners: [.topLeft, .topRight])
            
            CigaretteGlowDots(height: height, width: width, color: design.glow, animated: true)
            
        }
        .frame(width: width, height: height)
    }
}

// MARK: - Knocking the ash off

/// The ash on the end of one cigarette: how often it has been tapped, how
/// often that was enough, and when it last fell.
///
/// Three numbers because that is what somebody standing next to you needs
/// in order to see the same thing you did. `taps` changing is a flick they
/// should see, `drops` changing is ash on the ground, and `droppedAt` is
/// how long ago, which is how much has grown back - so somebody who looks
/// up late draws the same stub you are holding.
struct Ash: Equatable {

    var taps: Int = 0
    var drops: Int = 0
    var droppedAt: Date? = nil

    /// How long the ash takes to grow back to its full length.
    static let regrowth: TimeInterval = 30

    /// What is left on the end straight after it falls, as a fraction of
    /// the full length. Not nothing: the ember does not fall off with it.
    static let stub: Double = 0.3

    /// Below this there is nothing worth knocking off, and a tap is only
    /// a tap.
    static let worthDropping: Double = 0.6

    /// How long the ash is, from `stub` straight after a drop back to 1.
    func length(at now: Date = .now) -> Double {
        guard let droppedAt = droppedAt else { return 1 }
        let grown = max(0, now.timeIntervalSince(droppedAt)) / Self.regrowth
        return min(1, Self.stub + (1 - Self.stub) * grown)
    }
}

/// The finger doing the tapping.
///
/// One tap never does it. It takes two to four, rolled again after every
/// drop, so there is no rhythm to learn - which is what tapping ash off is
/// like, and is also what makes it something a companion can watch you do
/// rather than something that has simply happened.
struct AshTapper {

    var needed: Int
    private(set) var soFar: Int = 0

    init(needed: Int = Int.random(in: 2...4)) {
        self.needed = needed
    }

    /// One tap. True when this was the one that knocked it off.
    mutating func tap(_ ash: inout Ash, at now: Date = .now, next: Int = Int.random(in: 2...4)) -> Bool {

        ash.taps += 1

        // Nothing on the end yet. The tap still shows, and does not count
        // towards the next drop: tapping a bare ember for a while must not
        // mean the ash falls the instant there is some.
        guard ash.length(at: now) >= Ash.worthDropping else {
            soFar = 0
            return false
        }

        soFar += 1
        guard soFar >= needed else { return false }

        soFar = 0
        needed = next
        ash.drops += 1
        ash.droppedAt = now
        return true
    }
}

/// A flick of the wrist: the cigarette rocks about its filter and settles,
/// once for every tap. Used for your own cigarette and for the one beside
/// you, so what you do and what they see is one piece of code.
struct Knocked: ViewModifier {

    let taps: Int

    func body(content: Content) -> some View {

        // The other way each time, or two quick taps read as one.
        let kick: Double = taps.isMultiple(of: 2) ? -5 : 5

        content.keyframeAnimator(initialValue: 0.0, trigger: taps) { view, angle in
            view.rotationEffect(.degrees(angle), anchor: .bottom)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(kick, duration: 0.06)
                SpringKeyframe(0, duration: 0.5, spring: Spring(response: 0.16, dampingRatio: 0.22))
            }
        }
    }
}

/// The ash that came off, on its way down. Invisible except for the second
/// after `drops` changes.
struct FallingAsh: View {

    let design: CigDesign
    let width: CGFloat
    let height: CGFloat
    let drops: Int

    /// Falls away from whoever is standing on the other side.
    var mirrored: Bool = false

    private struct Fall {
        var x: Double = 0
        var y: Double = 0
        var turn: Double = 0
        var opacity: Double = 0
    }

    var body: some View {

        let side: Double = mirrored ? -1 : 1
        let far = Double(width) * 7

        Rectangle()
            .fill(LinearGradient(gradient: Gradient(colors: design.ashArray), startPoint: .leading, endPoint: .trailing))
            .frame(width: width, height: height)
            .keyframeAnimator(initialValue: Fall(), trigger: drops) { view, fall in
                view
                    .rotationEffect(.degrees(fall.turn))
                    .offset(x: fall.x, y: fall.y)
                    .opacity(fall.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    MoveKeyframe(1)
                    LinearKeyframe(1, duration: 0.45)
                    LinearKeyframe(0, duration: 0.45)
                }
                KeyframeTrack(\.y) {
                    MoveKeyframe(0)
                    CubicKeyframe(far * 0.18, duration: 0.3)
                    CubicKeyframe(far, duration: 0.6)
                }
                KeyframeTrack(\.x) {
                    MoveKeyframe(0)
                    LinearKeyframe(side * Double(width) * 1.4, duration: 0.9)
                }
                KeyframeTrack(\.turn) {
                    MoveKeyframe(0)
                    LinearKeyframe(side * 100, duration: 0.9)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview {
    CigaretteAshView(design: CigDesign.standard, height: 50, width: 50)
}
