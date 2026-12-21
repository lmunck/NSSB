//
//  AskStateMachineTests.swift
//  NSSBTests
//

// The ask, driven end to end with no network: idle -> asking -> lit(by:) ->
// done on one side, and idle -> an offer you can answer on the other.
//
// SimulatedPresenceService is the backend here, and it deliberately never
// answers an ask by itself - so every answer in this file is written by the
// test standing in for the other device, which is also the only honest way
// to test a gift.

import XCTest
import SwiftUI
@testable import NSSB

@MainActor
final class AskStateMachineTests: XCTestCase {

    private var service: SimulatedPresenceService!
    private var repository: PresenceRepository!

    override func setUp() async throws {

        // The repository remembers a break across launches in UserDefaults,
        // which in a test target is shared between tests.
        UserDefaults.standard.removeObject(forKey: "presence.liveBreakId")
        UserDefaults.standard.removeObject(forKey: "presence.liveBreakStart")

        service = SimulatedPresenceService()
        repository = PresenceRepository(service: service)
        await repository.start()
    }

    override func tearDown() async throws {
        BreakAsk.window = 8
        service = nil
        repository = nil
    }

    // MARK: - Asking

    func testItStartsIdle() {
        XCTAssertEqual(repository.ask, .idle)
    }

    func testAskingPutsAnAskOutThere() async throws {

        await repository.askForALight(design: design())

        let ask = try XCTUnwrap(repository.ask.openAsk)

        XCTAssertTrue(repository.ask.isAsking)
        XCTAssertEqual(ask.name, "Charcoal Gull")
        XCTAssertFalse(ask.claimed)
        XCTAssertEqual(service.askIds, [ask.id], "the ask should be the one document out there")
    }

    /// The rules reject an empty name outright, and a silent rejection would
    /// look exactly like nobody answering.
    func testAnUnnamedCigaretteStillGetsARolledName() async throws {

        await repository.askForALight(design: design(title: ""))

        let ask = try XCTUnwrap(repository.ask.openAsk)
        XCTAssertFalse(ask.name.isEmpty)
    }

    func testAskingTwiceDoesNotOpenASecondAsk() async throws {

        await repository.askForALight(design: design())
        let first = try XCTUnwrap(repository.ask.openAsk)

        await repository.askForALight(design: design())

        XCTAssertEqual(repository.ask.openAsk?.id, first.id)
        XCTAssertEqual(service.askIds.count, 1)
    }

    /// The cigarette going out has to end the ask with it, whatever the ask
    /// was doing.
    ///
    /// It only ever cleared a finished one, so an ask caught mid-handoff -
    /// by the break being cancelled, or by the watch overwriting it - stayed
    /// `.lit` for good. The row went on saying somebody was giving you a
    /// light, and `reachOut` refused to start because by its reading one was
    /// already in flight.
    func testTheCigaretteGoingOutMidHandoffLetsYouAskAgain() async throws {

        await repository.askForALight(design: design())
        let ask = try XCTUnwrap(repository.ask.openAsk)
        try await answer(ask, as: "Hollow Lantern", progress: 0.4)

        try await waitUntil("the light to arrive") {
            if case .lit = self.repository.ask { return true }
            return false
        }

        await repository.breakEnded()

        guard case .idle = repository.ask else {
            return XCTFail("the ask outlived the cigarette: \(repository.ask)")
        }

        await repository.reachOut(design: design())

        XCTAssertNotNil(repository.ask.openAsk, "could not ask anybody for a light afterwards")
        XCTAssertNotNil(repository.company.openWait, "could not wait for anybody afterwards")
    }

    // MARK: Being answered

    func testSomebodyAnsweringLightsYou() async throws {

        await repository.askForALight(design: design())
        let ask = try XCTUnwrap(repository.ask.openAsk)

        try await answer(ask, as: "Hollow Lantern", progress: 0.77)

        try await waitUntil("the light to arrive") {
            if case .lit = self.repository.ask { return true }
            return false
        }

        guard case .lit(let giver) = repository.ask else {
            return XCTFail("expected to be lit, got \(repository.ask)")
        }

        XCTAssertEqual(giver.name, "Hollow Lantern")
        XCTAssertEqual(giver.progress, 0.77, "their burn position is the point of storing it")
    }

    /// Answered means finished. An ask that has been granted must not be left
    /// standing in anyone's courtyard, and nothing is left behind.
    func testAnAnsweredAskIsTakenDown() async throws {

        await repository.askForALight(design: design())
        let ask = try XCTUnwrap(repository.ask.openAsk)

        try await answer(ask, as: "Hollow Lantern", progress: 0.2)

        try await waitUntil("the ask to be removed") { self.service.askIds.isEmpty }
    }

    func testTheHandoffEndsInDoneWithWhoGaveIt() async throws {

        await repository.askForALight(design: design())
        let ask = try XCTUnwrap(repository.ask.openAsk)
        try await answer(ask, as: "Hollow Lantern", progress: 0.4)

        try await waitUntil("the light to arrive") {
            if case .lit = self.repository.ask { return true }
            return false
        }

        repository.handoffFinished()

        guard case .done(let giver) = repository.ask else {
            return XCTFail("expected to be done, got \(repository.ask)")
        }
        XCTAssertEqual(giver?.name, "Hollow Lantern")
    }

    // MARK: Nobody answering

    func testEightSecondsOfSilenceLightsYourOwn() async throws {

        BreakAsk.window = 0.3

        await repository.askForALight(design: design())
        XCTAssertTrue(repository.ask.isAsking)

        // Both, because the state flips before the document is withdrawn -
        // and an unanswered ask must not be left hanging either.
        try await waitUntil("the ask to time out and be taken down") {
            self.repository.ask == .done(givenBy: nil) && self.service.askIds.isEmpty
        }
    }

    /// A light that arrives at 7.9 seconds is still a light.
    func testALightThatArrivesLateIsNotThrownAway() async throws {

        BreakAsk.window = 0.4

        await repository.askForALight(design: design())
        let ask = try XCTUnwrap(repository.ask.openAsk)

        try await Task.sleep(nanoseconds: 250_000_000)
        try await answer(ask, as: "Hollow Lantern", progress: 0.5)

        try await waitUntil("the light to arrive") {
            if case .lit = self.repository.ask { return true }
            return false
        }

        // And the timeout that was armed must not fire afterwards and
        // overwrite it with "nobody came".
        try await Task.sleep(nanoseconds: 400_000_000)

        if case .lit = repository.ask {} else {
            XCTFail("the timeout stole a light that had already arrived: \(repository.ask)")
        }
    }

    // MARK: Taking the question back

    func testLightingYourOwnWhileAskingTakesTheAskDown() async throws {

        await repository.askForALight(design: design())
        XCTAssertFalse(service.askIds.isEmpty)

        await repository.breakStarted(at: .now, design: design())

        XCTAssertEqual(repository.ask, .idle)
        XCTAssertTrue(service.askIds.isEmpty, "a cigarette asking for a light it no longer needs is a small lie")
    }

    func testCancellingAnAskReturnsToIdle() async throws {

        await repository.askForALight(design: design())
        await repository.cancelAsk()

        XCTAssertEqual(repository.ask, .idle)
        XCTAssertTrue(service.askIds.isEmpty)
    }

    func testClearingOnlyEverWorksOnAFinishedAsk() async throws {

        await repository.askForALight(design: design())

        repository.clearAsk()

        XCTAssertTrue(repository.ask.isAsking, "clearing must never be able to cut an ask short")
    }

    // MARK: - The other side

    func testALitSmokerSeesAnOpenAsk() async throws {

        let theirs = try await strangerAsks()
        await repository.breakStarted(at: .now, design: design())

        try await waitUntil("the offer to appear") {
            self.repository.offers.contains { $0.id == theirs.id }
        }
    }

    func testAnUnlitSmokerHasNothingToGive() async throws {

        let theirs = try await strangerAsks()

        await repository.offerLight(to: theirs)

        XCTAssertNil(repository.giving)
        XCTAssertEqual(service.askIds, [theirs.id], "the ask should be untouched")
    }

    func testGivingALightAnswersTheAskWithYourOwnBurnPosition() async throws {

        let theirs = try await strangerAsks()

        let startedAt = Date.now.addingTimeInterval(-Date.breakLength / 2)
        await repository.breakStarted(at: startedAt, design: design(title: "Hollow Lantern"))

        await repository.offerLight(to: theirs)

        XCTAssertEqual(repository.giving?.id, theirs.id)

        // What the asker will read.
        let answered = try await ask(theirs.id)
        XCTAssertTrue(answered.claimed)
        XCTAssertEqual(answered.giverName, "Hollow Lantern")
        XCTAssertEqual(answered.giverProgress ?? 0, 0.5, accuracy: 0.05)

        repository.offerFinished()
        XCTAssertNil(repository.giving)
    }

    /// Two people reach for their lighter at the same moment. The rules let
    /// exactly one claim through; here the other device has already won.
    func testOnlyTheFirstLightCounts() async throws {

        let theirs = try await strangerAsks()
        await repository.breakStarted(at: .now, design: design(title: "Hollow Lantern"))

        try await waitUntil("the offer to appear") {
            self.repository.offers.contains { $0.id == theirs.id }
        }

        // Somebody quicker.
        try await answer(theirs, as: "Paper Heron", progress: 0.1)

        await repository.offerLight(to: theirs)

        XCTAssertNil(repository.giving, "you cannot give a light somebody else already gave")
        XCTAssertFalse(repository.offers.contains { $0.id == theirs.id })

        let answered = try await ask(theirs.id)
        XCTAssertEqual(answered.giverName, "Paper Heron", "the first one wins")
    }

    func testTheOffersGoOutWithYourCigarette() async throws {

        _ = try await strangerAsks()
        await repository.breakStarted(at: .now, design: design())

        try await waitUntil("the offer to appear") { self.repository.offers.isEmpty == false }

        await repository.breakEnded()

        XCTAssertTrue(repository.offers.isEmpty, "an unlit cigarette has nothing to give")
        XCTAssertNil(repository.giving)
    }

    // MARK: - Helpers

    private func design(title: String = "Charcoal Gull") -> CigDesign {
        var design = CigDesign()
        design.title = title
        return design
    }

    /// Somebody else in the courtyard asks for a light.
    private func strangerAsks() async throws -> BreakAsk {
        let theirs = BreakAsk.opening(uid: "a-stranger", design: design(title: "Papery Kestrel"))
        try await service.openAsk(theirs)
        return theirs
    }

    /// The other device answering, which is the only thing that can.
    private func answer(_ ask: BreakAsk, as name: String, progress: Double) async throws {
        try await service.claimAsk(
            id: ask.id,
            giverName: name,
            giverDesign: design(title: name),
            giverProgress: progress,
            giverCountry: "JP",
            giverTzOffset: 32400
        )
    }

    private func ask(_ id: String) async throws -> BreakAsk {
        var found: BreakAsk?
        service.observeOwnAsk(id: id) { found = $0 }
        service.stopObservingOwnAsk()
        return try XCTUnwrap(found, "no ask \(id)")
    }

    private func waitUntil(
        _ what: String,
        timeout: TimeInterval = 2,
        _ condition: () -> Bool
    ) async throws {

        let deadline = Date.now.addingTimeInterval(timeout)

        while Date.now < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTFail("timed out waiting for \(what)")
    }
}

// MARK: - Stand-ins, and lighting whoever asks

// Somebody the app made up, and a lit cigarette that answers by itself.
//
// Both are off for a repository that is handed its service, which is every
// other test in this target, so each test here turns on exactly the one it
// is about. The stand-in's counter lives in a defaults suite of its own for
// the same reason: the app hosting these tests has a real one.

@MainActor
final class StandInTests: XCTestCase {

    private static let suite = "StandInTests"

    private var defaults: UserDefaults!
    private var service: SimulatedPresenceService!

    override func setUp() async throws {

        UserDefaults.standard.removeObject(forKey: "presence.liveBreakId")
        UserDefaults.standard.removeObject(forKey: "presence.liveBreakStart")

        UserDefaults().removePersistentDomain(forName: Self.suite)
        defaults = UserDefaults(suiteName: Self.suite)

        // Nobody invented by the service: an empty courtyard is the only
        // one a stand-in ever walks out into.
        service = SimulatedPresenceService(crowd: 0)
    }

    override func tearDown() async throws {
        BreakAsk.window = 8
        UserDefaults().removePersistentDomain(forName: Self.suite)
        defaults = nil
        service = nil
    }

    // MARK: When

    func testAStandInIsPartOfEveryThirdSmokeWhenTheGapIsThree() {

        let schedule = self.schedule(every: 3)

        XCTAssertFalse(schedule.isDue)
        schedule.smokeStarted(withStandIn: false)
        XCTAssertFalse(schedule.isDue)
        schedule.smokeStarted(withStandIn: false)
        XCTAssertTrue(schedule.isDue, "the third smoke is the one")

        schedule.smokeStarted(withStandIn: true)
        XCTAssertFalse(schedule.isDue, "and then the count starts again")
    }

    /// Due and unused stays due: a smoke with real people in it is not one
    /// that used the stand-in up.
    func testASmokeWithoutOneLeavesItDue() {

        let schedule = self.schedule(every: 2)

        schedule.smokeStarted(withStandIn: false)
        XCTAssertTrue(schedule.isDue)
        schedule.smokeStarted(withStandIn: false)
        XCTAssertTrue(schedule.isDue)
    }

    // MARK: Being given a light

    func testAStandInAnswersWhenNobodyElseIsOutThere() async throws {

        let repository = try await self.repository(every: 1)

        await repository.askForALight(design: design())

        try await waitUntil("the stand-in to answer") {
            if case .lit = repository.ask { return true }
            return false
        }

        guard case .lit(let giver) = repository.ask else { return XCTFail("not lit") }
        XCTAssertEqual(giver.country, StandIn.country, "a stand-in has to say that it is one")
        XCTAssertNotNil(cigNameParts(giver.name), "and has a name the app could have rolled")

        repository.handoffFinished()

        let beside = try XCTUnwrap(repository.company.companions.first)
        XCTAssertTrue(beside.isStandIn)
        XCTAssertEqual(beside.flag, StandIn.flag)

        try await waitUntil("your ask to be taken down") { self.service.askIds.isEmpty }
    }

    func testNobodyAnswersOnASmokeThatIsNotTheirs() async throws {

        BreakAsk.window = 0.3
        let repository = try await self.repository(every: 3)

        await repository.askForALight(design: design())

        try await waitUntil("the ask to run out") { repository.ask == .done(givenBy: nil) }
        XCTAssertFalse(repository.courtyard.contains { $0.isStandIn })
    }

    func testNobodyIsMadeUpWhileSomebodyRealIsOutThere() async throws {

        BreakAsk.window = 0.3
        service = SimulatedPresenceService(crowd: 2)
        let repository = try await self.repository(every: 1, early: true)

        try await waitUntil("the real two") { repository.courtyard.count == 2 }

        await repository.askForALight(design: design())

        try await waitUntil("the ask to run out") { repository.ask == .done(givenBy: nil) }
        XCTAssertEqual(repository.courtyard.count, 2)
        XCTAssertFalse(repository.courtyard.contains { $0.isStandIn })
    }

    // MARK: Standing there

    func testAnEarlyStandInIsADotInTheCourtyard() async throws {

        let repository = try await self.repository(every: 1, early: true)

        try await waitUntil("the stand-in to come out") { repository.courtyard.count == 1 }

        let out = try XCTUnwrap(repository.courtyard.first)
        XCTAssertTrue(out.isStandIn)
        XCTAssertTrue(out.isLive())
        XCTAssertEqual(out.flag, StandIn.flag)
        XCTAssertEqual(repository.othersCount, 1, "a dot with 'quiet out here' over it is worse than either")
    }

    func testAShyStandInDoesNotComeOutUntilSomethingHappens() async throws {

        let repository = try await self.repository(every: 1, early: false)

        try await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertTrue(repository.courtyard.isEmpty)
    }

    // MARK: Asking you

    func testAStandInAsksDuringYourBreakAndIsLitWithoutATap() async throws {

        let repository = try await self.repository(every: 1, autoLight: true)

        await repository.breakStarted(at: .now, design: design())

        try await waitUntil("the stand-in to be lit") { repository.giving != nil }

        let lit = try XCTUnwrap(repository.giving)
        XCTAssertTrue(lit.isStandIn)
        XCTAssertTrue(service.askIds.isEmpty, "a stand-in is never written anywhere")

        repository.offerFinished()

        XCTAssertEqual(repository.company.companions.map(\.name), [lit.name])
        XCTAssertTrue(repository.offers.isEmpty)
        XCTAssertTrue(
            repository.courtyard.contains { $0.name == lit.name && $0.isStandIn },
            "lit, they are one more cigarette out here"
        )
    }

    func testAStandInWhoIsNotLitGoesBackIn() async throws {

        BreakAsk.window = 0.3
        let repository = try await self.repository(every: 1, autoLight: false)

        await repository.breakStarted(at: .now, design: design())

        try await waitUntil("the stand-in to ask") { repository.offers.isEmpty == false }
        try await waitUntil("and to give up") { repository.offers.isEmpty }

        XCTAssertNil(repository.giving)
    }

    // MARK: Lighting whoever asks

    func testALitCigaretteAnswersARealAskByItself() async throws {

        let repository = PresenceRepository(service: service, autoLight: true)
        repository.autoLightBeat = 0.05
        await repository.start()

        let theirs = BreakAsk.opening(uid: "a-stranger", design: design(title: "Papery Kestrel"))
        try await service.openAsk(theirs)

        await repository.breakStarted(at: .now, design: design())

        try await waitUntil("the light to be given") { repository.giving?.id == theirs.id }

        var answered: BreakAsk?
        service.observeOwnAsk(id: theirs.id) { answered = $0 }
        service.stopObservingOwnAsk()
        XCTAssertEqual(answered?.claimed, true, "this one is real, so it has to be claimed for real")
        XCTAssertEqual(answered?.giverName, "Charcoal Gull")
    }

    func testWithTheSettingOffAnAskWaitsForATap() async throws {

        let repository = PresenceRepository(service: service, autoLight: false)
        repository.autoLightBeat = 0.05
        await repository.start()

        let theirs = BreakAsk.opening(uid: "a-stranger", design: design(title: "Papery Kestrel"))
        try await service.openAsk(theirs)

        await repository.breakStarted(at: .now, design: design())

        try await waitUntil("the offer to appear") { repository.offers.isEmpty == false }
        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertNil(repository.giving)
    }

    // MARK: Embers

    func testTheDarkAlwaysHoldsTwoOrThreeEmbersOfDifferentColours() async throws {

        let repository = try await self.repository(every: 3)

        XCTAssertTrue((2...3).contains(repository.echoes.count), "got \(repository.echoes.count)")
        XCTAssertTrue(repository.echoes.allSatisfy { $0.isStandIn })
        XCTAssertTrue(repository.echoes.allSatisfy { $0.isLive() == false }, "an ember is a cigarette that went out")

        let hues = repository.echoes.map { hue(of: $0.design.glow) }.sorted()
        for (near, far) in zip(hues, hues.dropFirst()) {
            XCTAssertGreaterThan(far - near, 0.2, "two embers the same colour read as one")
        }

        XCTAssertEqual(Set(repository.echoes.map(\.name)).count, repository.echoes.count)
    }

    func testComingBackDoesNotRearrangeTheDark() async throws {

        let repository = try await self.repository(every: 3)
        let before = repository.echoes

        repository.leaveCourtyard()
        await repository.enterCourtyard()

        XCTAssertEqual(repository.echoes, before)
    }

    func testNobodyIsMadeUpForARepositoryThatWasNotAskedTo() async throws {

        let repository = PresenceRepository(service: service)
        await repository.start()

        XCTAssertTrue(repository.echoes.isEmpty)
        XCTAssertFalse(repository.autoLight)
    }

    // MARK: - Helpers

    private func schedule(every gap: Int, early: Bool = false) -> StandInSchedule {
        var schedule = StandInSchedule()
        schedule.defaults = defaults
        schedule.gap = gap...gap
        schedule.answerDelay = 0.05...0.05
        schedule.askDelay = 0.05...0.05
        schedule.comesOutEarly = { early }
        return schedule
    }

    private func repository(
        every gap: Int,
        early: Bool = false,
        autoLight: Bool = false
    ) async throws -> PresenceRepository {

        let repository = PresenceRepository(
            service: service,
            standIns: schedule(every: gap, early: early),
            autoLight: autoLight
        )
        repository.autoLightBeat = 0.05
        await repository.start()
        return repository
    }

    private func design(title: String = "Charcoal Gull") -> CigDesign {
        var design = CigDesign()
        design.title = title
        return design
    }

    private func hue(of color: Color) -> Double {
        var hue: CGFloat = 0
        UIColor(color).getHue(&hue, saturation: nil, brightness: nil, alpha: nil)
        return Double(hue)
    }

    private func waitUntil(
        _ what: String,
        timeout: TimeInterval = 2,
        _ condition: () -> Bool
    ) async throws {

        let deadline = Date.now.addingTimeInterval(timeout)

        while Date.now < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTFail("timed out waiting for \(what)")
    }
}

// MARK: - A light taken rather than given

/// Lighting whoever asks, with the lighter's phone in their pocket: the
/// offer is on their break, the asker takes it, and the lighter finds out
/// when they next look.
@MainActor
final class TakenLightTests: XCTestCase {

    private var service: SimulatedPresenceService!

    override func setUp() async throws {
        UserDefaults.standard.removeObject(forKey: "presence.liveBreakId")
        UserDefaults.standard.removeObject(forKey: "presence.liveBreakStart")
        service = SimulatedPresenceService(crowd: 0)
    }

    override func tearDown() async throws {
        BreakAsk.window = 8
        service = nil
    }

    // MARK: Asking

    func testAnAskTakesALightFromACigaretteThatOffersOne() async throws {

        let lender = stranger("Ashen Heron", offers: true, burnt: 0.4)
        service.strangerPublishes(lender)

        let repository = try await self.repository()
        await repository.askForALight(design: design())

        try await waitUntil("the light to be taken") {
            if case .lit = repository.ask { return true }
            return false
        }

        guard case .lit(let giver) = repository.ask else { return XCTFail("not lit") }
        XCTAssertEqual(giver.name, lender.name)
        XCTAssertEqual(giver.progress, 0.4, accuracy: 0.05, "they are as far down theirs as they are")

        // The ask is how the lighter finds out, so it is still there.
        XCTAssertEqual(service.askIds.count, 1)

        repository.handoffFinished()
        XCTAssertEqual(repository.company.companions.map(\.name), [lender.name])

        // And it goes when the cigarette it lit does.
        await repository.breakStarted(at: .now, design: design())
        await repository.breakEnded()
        try await waitUntil("the ask to be taken down") { self.service.askIds.isEmpty }
    }

    func testAnAskLeavesACigaretteAloneThatDoesNotOffer() async throws {

        service.strangerPublishes(stranger("Ashen Heron", offers: false, burnt: 0.4))

        let repository = try await self.repository()
        await repository.askForALight(design: design())

        try await Task.sleep(nanoseconds: 250_000_000)

        XCTAssertTrue(repository.ask.isAsking, "nobody offered, so it is still a question")
    }

    func testNobodyTakesALightFromTheLastOfSomebodysCigarette() async throws {

        service.strangerPublishes(stranger("Ashen Heron", offers: true, burnt: 0.97))

        let repository = try await self.repository()
        await repository.askForALight(design: design())

        try await Task.sleep(nanoseconds: 250_000_000)

        XCTAssertTrue(repository.ask.isAsking)
    }

    // MARK: Offering

    func testABreakSaysWhetherItOffers() async throws {

        let offering = try await self.repository(autoLight: true)
        await offering.breakStarted(at: .now, design: design())
        XCTAssertEqual(service.publishedBreaks.first?.autoLight, true)
        await offering.breakEnded()

        let keeping = try await self.repository(autoLight: false)
        await keeping.breakStarted(at: .now, design: design())
        XCTAssertNil(try XCTUnwrap(service.publishedBreaks.first).autoLight)
    }

    func testSomebodyWhoTookALightAMinuteAgoIsBesideYouWhenYouLook() async throws {

        let repository = try await self.repository(autoLight: true)
        await repository.breakStarted(at: .now.addingTimeInterval(-120), design: design())
        let mine = try XCTUnwrap(service.publishedBreaks.first)

        let theirs = taken("Papery Kestrel", from: mine, ago: 60)
        try await service.openAsk(theirs)

        try await waitUntil("them to be beside you") { repository.company.companions.isEmpty == false }

        let beside = try XCTUnwrap(repository.company.companions.first)
        XCTAssertEqual(beside.name, theirs.name)
        XCTAssertEqual(beside.progress(), 60 / Date.breakLength, accuracy: 0.05, "a minute into theirs, not fresh")
        XCTAssertNil(repository.giving, "nothing to play: it happened a minute ago")
    }

    func testALightTakenAsYouLookPlaysLikeOneYouGave() async throws {

        let repository = try await self.repository(autoLight: true)
        await repository.breakStarted(at: .now.addingTimeInterval(-120), design: design())
        let mine = try XCTUnwrap(service.publishedBreaks.first)

        let theirs = taken("Papery Kestrel", from: mine, ago: 0)
        try await service.openAsk(theirs)

        try await waitUntil("the handoff") { repository.giving?.id == theirs.id }

        repository.offerFinished()
        XCTAssertEqual(repository.company.companions.map(\.name), [theirs.name])
    }

    func testOnlyTheLatestOfSeveralComesToStandWithYou() async throws {

        // A break the app was killed during is republished under the id it
        // had, which is what lets both asks be there before anything is
        // listening - as they would be for somebody coming back to the app.
        let startedAt = Date.now.addingTimeInterval(-200)
        UserDefaults.standard.set("the-break", forKey: "presence.liveBreakId")
        UserDefaults.standard.set(startedAt.timeIntervalSince1970, forKey: "presence.liveBreakStart")

        let mine = BreakPresence.starting(at: startedAt, id: "the-break", uid: "me", design: design())
        let earlier = taken("Papery Kestrel", from: mine, ago: 150)
        let later = taken("Charcoal Gull", from: mine, ago: 40)
        try await service.openAsk(earlier)
        try await service.openAsk(later)

        let repository = try await self.repository(autoLight: true)
        await repository.breakStarted(at: startedAt, design: design(title: "Papery Kestrel"))
        XCTAssertEqual(service.publishedBreaks.map(\.id), ["the-break"])

        try await waitUntil("somebody to be beside you") { repository.company.companions.isEmpty == false }
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(repository.company.companions.map(\.id), [later.id])
    }

    func testTheyGoWhenTheirAskDoes() async throws {

        let repository = try await self.repository(autoLight: true)
        await repository.breakStarted(at: .now.addingTimeInterval(-120), design: design())
        let mine = try XCTUnwrap(service.publishedBreaks.first)

        let theirs = taken("Papery Kestrel", from: mine, ago: 60)
        try await service.openAsk(theirs)
        try await waitUntil("them to be beside you") { repository.company.companions.isEmpty == false }

        // They stubbed theirs out, which takes the ask with it.
        try await service.withdrawAsk(id: theirs.id)

        try await waitUntil("them to go back in") { repository.company.companions.isEmpty }
    }

    func testABreakThatDoesNotOfferHearsNothing() async throws {

        let repository = try await self.repository(autoLight: false)
        await repository.breakStarted(at: .now.addingTimeInterval(-120), design: design())
        let mine = try XCTUnwrap(service.publishedBreaks.first)

        try await service.openAsk(taken("Papery Kestrel", from: mine, ago: 60))
        try await Task.sleep(nanoseconds: 150_000_000)

        XCTAssertTrue(repository.company.companions.isEmpty)
    }

    // MARK: - Helpers

    private func repository(autoLight: Bool = false) async throws -> PresenceRepository {
        let repository = PresenceRepository(service: service, autoLight: autoLight)
        repository.autoLightBeat = 0.05
        repository.borrowBeat = 0.05
        await repository.start()
        return repository
    }

    private func design(title: String = "Charcoal Gull") -> CigDesign {
        var design = CigDesign()
        design.title = title
        return design
    }

    /// Somebody else's lit cigarette, `burnt` of the way down.
    private func stranger(_ name: String, offers: Bool, burnt: Double) -> BreakPresence {
        BreakPresence.starting(
            at: .now.addingTimeInterval(-burnt * Date.breakLength),
            uid: "a-stranger",
            design: design(title: name),
            autoLight: offers
        )
    }

    /// Somebody else's ask, answered in the name of `mine` that long ago.
    private func taken(_ name: String, from mine: BreakPresence, ago: TimeInterval) -> BreakAsk {
        let when = Date.now.addingTimeInterval(-ago)
        var ask = BreakAsk.opening(at: when.addingTimeInterval(-2), uid: "a-stranger", design: design(title: name))
        ask.claimed = true
        ask.giverName = mine.name
        ask.giverDesign = mine.design
        ask.giverProgress = mine.progress(at: when)
        ask.giverBreakId = mine.id
        ask.claimedAt = when
        return ask
    }

    private func waitUntil(
        _ what: String,
        timeout: TimeInterval = 2,
        _ condition: () -> Bool
    ) async throws {

        let deadline = Date.now.addingTimeInterval(timeout)

        while Date.now < deadline {
            if condition() { return }
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTFail("timed out waiting for \(what)")
    }
}
