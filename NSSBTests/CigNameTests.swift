//
//  CigNameTests.swift
//  NSSBTests
//

// The name is the identity a stranger sees in the courtyard, and nobody can
// type one any more - so the vocabulary and the re-roll mechanics are the only
// thing standing between a user and a nameless cigarette.

import XCTest
@testable import NSSB

final class CigNameTests: XCTestCase {
    
    func testGeneratedNameIsTwoCapitalisedWords() {
        for _ in 0..<200 {
            let name = randomCigaretteName()
            let words = name.split(separator: " ")
            XCTAssertEqual(words.count, 2, "\(name) is not two words")
            for word in words {
                XCTAssertTrue(word.first?.isUppercase == true, "\(name) is not capitalised")
            }
            XCTAssertFalse(name.contains(where: \.isNumber), "\(name) still has digits")
            XCTAssertFalse(name.contains("-"), "\(name) contains a hyphen")
        }
    }
    
    func testGeneratedNameIsAlwaysRecognisedAsAPoolName() {
        for _ in 0..<200 {
            let name = randomCigaretteName()
            XCTAssertNotNil(cigNameParts(name), "\(name) did not parse back")
            XCTAssertFalse(isLegacyCigName(name), "\(name) read as a legacy name")
        }
    }
    
    func testTheTwoHalvesAreNeverTheSameWord() {
        for _ in 0..<500 {
            let parts = cigNameParts(randomCigaretteName())
            XCTAssertNotEqual(parts?.adjective.lowercased(), parts?.noun.lowercased())
        }
    }
    
    // MARK: Legacy names
    
    func testTypedNamesAreRecognisedAsLegacy() {
        for typed in ["Dad's Brand", "Last One I Swear", "nonsense", "Hollow"] {
            XCTAssertTrue(isLegacyCigName(typed), "\(typed) should be legacy")
        }
    }
    
    func testBlankTitlesAreUnnamedRatherThanLegacy() {
        // A strikethrough over nothing looks like a bug, so whitespace counts
        // as never-named rather than as something to migrate.
        for blank in ["", " ", "   ", "\n", "\t "] {
            XCTAssertFalse(isLegacyCigName(blank), "\(blank.debugDescription) should read as unnamed")
        }
    }
    
    func testEmptyNameIsUnnamedRatherThanLegacy() {
        XCTAssertFalse(isLegacyCigName(""))
        XCTAssertNil(cigNameParts(""))
    }
    
    func testTwoWordsNotFromTheVocabularyAreLegacy() {
        XCTAssertTrue(isLegacyCigName("Zebra Spaceship"))
        XCTAssertNil(cigNameParts("Zebra Spaceship"))
    }
    
    // MARK: Re-rolling one wheel
    
    func testRerollingTheAdjectiveKeepsTheNoun() {
        for _ in 0..<200 {
            let before = randomCigaretteName()
            let after = rerollCigAdjective(in: before)
            guard let b = cigNameParts(before), let a = cigNameParts(after) else {
                return XCTFail("\(before) -> \(after) did not parse")
            }
            XCTAssertEqual(b.noun, a.noun, "the noun moved")
            XCTAssertNotEqual(b.adjective, a.adjective, "the adjective did not change")
        }
    }
    
    func testRerollingTheNounKeepsTheAdjective() {
        for _ in 0..<200 {
            let before = randomCigaretteName()
            let after = rerollCigNoun(in: before)
            guard let b = cigNameParts(before), let a = cigNameParts(after) else {
                return XCTFail("\(before) -> \(after) did not parse")
            }
            XCTAssertEqual(b.adjective, a.adjective, "the adjective moved")
            XCTAssertNotEqual(b.noun, a.noun, "the noun did not change")
        }
    }
    
    /// A tap on a word must always visibly do something.
    func testRerollNeverReturnsTheWordItReplaced() {
        var name = randomCigaretteName()
        for _ in 0..<300 {
            let next = Bool.random() ? rerollCigAdjective(in: name) : rerollCigNoun(in: name)
            XCTAssertNotEqual(next, name, "a re-roll was a no-op")
            name = next
        }
    }
    
    /// Rolling from a legacy or empty title produces a whole fresh name rather
    /// than trying to keep half of something that was never two words.
    func testRerollingFromALegacyNameProducesAPoolName() {
        for seed in ["", "Dad's Brand", "Zebra Spaceship"] {
            XCTAssertNotNil(cigNameParts(rerollCigAdjective(in: seed)))
            XCTAssertNotNil(cigNameParts(rerollCigNoun(in: seed)))
        }
    }
    
    // MARK: What leaves the device
    
    /// 1.x had a text field, and a share link carries whatever title its
    /// sender gave it. Neither may reach a stranger: the courtyard has no
    /// typing in it, and the rules can only measure a name, not read it.
    func testATypedNameNeverGoesOutToTheCourtyard() {
        for typed in ["Dad's Brand", "Zebra Spaceship", "call me on 555 0100",
                      "x", String(repeating: "long ", count: 40)] {
            let name = courtyardName(for: typed)
            XCTAssertNotNil(cigNameParts(name), "\(typed) went out as \(name)")
            XCTAssertLessThanOrEqual(name.count, 32)
        }
    }
    
    /// The rules refuse an update that changes a break's name, so a break
    /// republished after a relaunch has to go out under the one it had.
    func testATypedNameAlwaysStandsInAsTheSameStranger() {
        XCTAssertEqual(courtyardName(for: "Dad's Brand"), courtyardName(for: "Dad's Brand"))
        XCTAssertNotEqual(courtyardName(for: "Dad's Brand"), courtyardName(for: "Mum's Brand"))
    }
    
    func testARolledNameGoesOutAsItself() {
        for _ in 0..<200 {
            let name = randomCigaretteName()
            XCTAssertEqual(courtyardName(for: name), name)
        }
    }
    
    func testANamelessCigaretteIsRolledOneOnTheWayOut() {
        for blank in ["", "   "] {
            XCTAssertNotNil(cigNameParts(courtyardName(for: blank)))
        }
    }
    
    /// All three documents, name and design both: the design is published
    /// whole, so a title left inside it is a typed name published anyway.
    func testEveryCourtyardDocumentCarriesARolledNameAndNothingTyped() {
        
        var design = CigDesign()
        design.title = "Dad's Brand"
        
        let presence = BreakPresence.starting(at: .now, uid: "u", design: design)
        let ask = BreakAsk.opening(uid: "u", design: design)
        let wait = BreakWait.opening(uid: "u", design: design)
        
        for (name, title) in [(presence.name, presence.design.title),
                              (ask.name, ask.design.title),
                              (wait.name, wait.design.title)] {
            XCTAssertNotNil(cigNameParts(name), "\(name) is not a rolled name")
            XCTAssertEqual(title, name, "the design went out still titled \(title)")
        }
        
        // One person, so one stranger, whichever way they came out.
        XCTAssertEqual(presence.name, ask.name)
        XCTAssertEqual(presence.name, wait.name)
        
        // And their own cigarette is still called what they called it.
        XCTAssertEqual(design.title, "Dad's Brand")
    }
    
    // MARK: The vocabulary itself
    
    func testVocabularyContainsNothingUnpublishable() {
        
        // The old generator drew nouns from a general English dictionary. These
        // are the words that were in it, and must never come back.
        let banned: Set<String> = [
            "abortion", "abuse", "bomb", "cancer", "death", "gun", "racism",
            "rape", "slave", "suicide", "terrorist", "abdomen", "pancreas",
            "vomit", "atm", "cd", "suv", "tv"
        ]
        
        var seen = Set<String>()
        for _ in 0..<4000 {
            for word in randomCigaretteName().split(separator: " ") {
                seen.insert(word.lowercased())
            }
        }
        
        let hits = seen.intersection(banned)
        XCTAssertTrue(hits.isEmpty, "vocabulary still contains \(hits.sorted())")
    }
    
    func testNamesStayShortEnoughForTheRules() {
        // firestore.rules caps the published name at 32 characters.
        for _ in 0..<2000 {
            XCTAssertLessThanOrEqual(randomCigaretteName().count, 32)
        }
    }
}
