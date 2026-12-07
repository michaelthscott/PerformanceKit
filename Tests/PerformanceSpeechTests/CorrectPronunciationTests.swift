//
//  CorrectPronunciationTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 22/09/2026.
//

import Foundation
import AVFoundation
import Testing
@testable import PerformanceSpeech
import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

struct CorrectPronunciationTests {
    let connaught = CorrectPronunciation(ipa: "kɒnɔːt", location: 4, length: 9)

    @Test func testEquatable() {
        #expect(connaught == CorrectPronunciation(ipa: "kɒnɔːt", location: 4, length: 9))
        #expect(connaught != CorrectPronunciation(ipa: "kɒnɔːt", location: 0, length: 9))
        #expect(connaught != CorrectPronunciation(ipa: "kɒnɔːt", location: 4, length: 4))
        #expect(connaught != CorrectPronunciation(ipa: "kɒnɔt", location: 4, length: 9))
    }

    /// Pronunciations are archived with the parts of a line, so they have to survive a round trip.
    @Test func testCodable() throws {
        let data = try PropertyListEncoder().encode([connaught])
        let copy = try PropertyListDecoder().decode([CorrectPronunciation].self, from: data)
        #expect(copy == [connaught])
    }

    /// The location and length address a range of the part's string, and are applied as written.
    @Test func testAppliedToAPart() {
        let string = Declamation(string: "The Connaught Square", pronunciations: [connaught], position: .end).attributedString
        let key = NSAttributedString.Key(rawValue: AVSpeechSynthesisIPANotationAttribute)
        let range = NSRange(location: 0, length: string.length)
        var found: [String] = []
        string.enumerateAttribute(key, in: range) { value, _, _ in
            if let ipa = value as? String {
                found.append(ipa)
            }
        }
        #expect(found == ["kɒnɔːt"])
    }
}
