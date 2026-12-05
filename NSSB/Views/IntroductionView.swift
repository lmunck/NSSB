//
//  IntroductionView.swift
//  NSSB
//

// What the courtyard is, said once, before anybody has to guess.
//
// The app had no onboarding of any kind, which was fine while the only thing
// in it was a cigarette you tap. The courtyard is not self-evident: the ask
// goes to the whole yard rather than to a person, you can stand out there
// unlit waiting for somebody, strangers burn at their own place in their own
// break, and none of it is kept. Handed to a tester cold, that produces
// feedback about confusion instead of feedback about the idea.
//
// Four cards on the black, over a cigarette you can just about see. No
// illustrations, no phone mockups, nothing to swipe: the app is one tall
// cigarette on a dark screen, and this has to read like the rest of it.
//
// And it has to sound like the rest of it. The first version of these words
// explained the courtyard accurately and in earnest, and the owner threw it
// out on 2026-12-05: the info panel is deadpan about capillaries and surgeon
// generals, and an introduction that reads like a privacy notice belongs to
// a different app. Every fact is still on the cards. It just is not allowed
// to be solemn about it.

import SwiftUI

/// One card.
///
/// A value rather than a view, so the words can be tested and photographed
/// without standing up the overlay around them.
struct IntroductionBeat: Identifiable, Equatable {

    let id: Int
    let title: String
    let body: String
}

/// The words, in order.
///
/// Four, deliberately. Three cannot separate asking for a light from giving
/// one - they are the two halves of one gesture but they happen at opposite
/// ends of a break, and sharing a card makes them sound like one action. Five
/// means nobody reads the last one.
enum CourtyardIntroduction {

    static let beats: [IntroductionBeat] = [

        IntroductionBeat(
            id: 0,
            title: "A break without the cigarette",
            body: """
            Tap the cigarette and it burns for five minutes. Go outside. \
            Stare at a wall, a pigeon, or the middle distance. Nothing is \
            lit and nothing is inhaled, which your capillaries have asked \
            us to mention. The smoking was never the good part anyway.
            """
        ),

        IntroductionBeat(
            id: 1,
            title: "You are not out here alone",
            body: """
            Those dots are other people not smoking, right now, somewhere. \
            Tap one for the name they rolled and whether it is day or \
            night where they are. That is the whole acquaintance: no chat, \
            no profiles, no remarks about the weather. Exactly as sociable \
            as a smoke break should be.
            """
        ),

        IntroductionBeat(
            id: 2,
            title: "Got a light?",
            body: """
            Before you light up, you can ask. The ask goes to the whole \
            courtyard and never to one person, so nobody has to pat their \
            pockets and apologise. Whoever answers first wanders over and \
            lights yours. If nobody does, you light your own, like an adult.
            """
        ),

        IntroductionBeat(
            id: 3,
            title: "Be the one who answers",
            body: """
            While yours is lit, anybody out there holding an unlit one is \
            hoping. Tap them and they get a light. It costs you nothing, \
            which is the going rate. When your cigarette goes out so does \
            your dot, and nothing is kept about who you stood next to. \
            Very discreet. Now back to work.
            """
        )
    ]

    /// The last card does not offer "next", because there is nothing next.
    /// It says the thing the app is for.
    static let finish = "light one up"

    /// Where it is recorded that somebody has been through this.
    ///
    /// Written the moment the overlay goes up rather than when it is
    /// finished: somebody who force-quits halfway through has still seen it,
    /// and an introduction that comes back because you left the app is an
    /// app arguing with you.
    static let seenKey = "courtyard.introductionSeen"
}

/// The introduction itself.
struct IntroductionView: View {

    /// Called when the last card is done, and when somebody skips. Both end
    /// the same way: an introduction you cannot get out of is worse than no
    /// introduction at all.
    let done: () -> Void

    /// Which card is up. Starts at the beginning even when this is the
    /// second time somebody has asked to see it.
    @State private var beat: Int

    /// Which card to open on.
    ///
    /// The app never passes this and never should - an introduction that
    /// begins in the middle is not an introduction. The render harness does,
    /// because `ImageRenderer` draws a view once with nothing running, so
    /// three of the four cards cannot be reached by tapping. Same seam, and
    /// the same reason, as `BesideYouView`'s `settled`.
    init(startingAt beat: Int = 0, done: @escaping () -> Void) {
        self.done = done
        self._beat = State(initialValue: beat)
    }

    private var card: IntroductionBeat { CourtyardIntroduction.beats[beat] }
    private var isLast: Bool { beat == CourtyardIntroduction.beats.count - 1 }

    var body: some View {

        ZStack {

            // Black, and both halves of that took a picture to settle.
            //
            // It started as a veil, so the cigarette showed through and the
            // first card was plainly about the thing on the screen. A
            // screenshot of the real app says translucency cannot choose
            // what survives it: the score row, the menu icons and "got a
            // light?" came through just as well, and this view's own marks
            // landed in the middle of the numbers.
            //
            // Drawing a cigarette in here instead was worse in a quieter
            // way. `DistantCigaretteView` is the courtyard's, and everybody
            // in the courtyard is lit - so the card reading "nothing is lit
            // and nothing is inhaled" had an ember burning behind the
            // sentence. The cigarette is two taps away and does not need
            // standing in for.
            Color.black
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {

                // Out, at any point except the last card - where "next" has
                // already become the way out and a second escape beside it
                // is just two buttons saying the same thing.
                HStack {
                    Spacer()
                    if isLast == false {
                        Text("skip")
                            .font(.footnote)
                            .foregroundStyle(Color.foregroundInactive)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                            .onTapGesture(perform: done)
                    }
                }
                .frame(height: 36)

                VStack(alignment: .leading, spacing: 16) {

                    Text(card.title)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Color.foregroundActive)

                    Text(card.body)
                        .font(.callout)
                        .lineSpacing(4)
                        .foregroundStyle(Color.foregroundInactive)
                }
                // Keyed on the card, so one set of words fades out and the
                // next fades in rather than the paragraph being edited in
                // place while somebody is reading it.
                .id(beat)
                .transition(.opacity)
                // Pinned to one line down the screen rather than centred
                // between two spacers. Centred, a long card and a short one
                // put their titles 70 points apart, so the cross-fade was
                // also a jump - and the heading is the one thing on the
                // card the eye comes back to. Growing text grows downwards
                // into the space below.
                .padding(.top, 150)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                HStack(spacing: 16) {

                    // Where you are. Capsules rather than dots, in the same
                    // 3pt bar the wait drains along, because the app has
                    // one vocabulary for "this is how far through you are".
                    ForEach(CourtyardIntroduction.beats) { mark in
                        Capsule()
                            .fill(mark.id == beat
                                  ? Color.accent
                                  : Color.foregroundInactive.opacity(0.35))
                            .frame(width: mark.id == beat ? 18 : 6, height: 3)
                    }

                    Spacer()

                    // The same capsule as "got a light?", which is the first
                    // thing this introduction is teaching somebody to look
                    // for. Not a tap target of its own: the whole card
                    // advances, and this says so.
                    Text(isLast ? CourtyardIntroduction.finish : "next")
                        .font(.footnote)
                        .foregroundStyle(Color.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().stroke(Color.accent.opacity(0.5), lineWidth: 1)
                        )
                }
                .frame(height: 36)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
        }
        // Anywhere. Four cards is three taps, and three taps that have to
        // find a button are three taps somebody spends looking for it.
        .contentShape(Rectangle())
        .onTapGesture(perform: advance)
    }

    private func advance() {
        guard isLast == false else { return done() }
        withAnimation(.easeInOut(duration: 0.25)) { beat += 1 }
    }
}

#Preview {
    IntroductionView(done: {})
}
