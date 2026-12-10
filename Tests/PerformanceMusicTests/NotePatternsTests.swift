//
//  NotePatternsTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 10/12/2026.
//

import Foundation
import Testing
@testable import PerformanceMusic
import PerformanceUtilities

struct NotePatternsTests {

    /// Patterns written as JSON read back the same, sets in the same order.
    @Test func testJSONRoundTrip() throws {
        let read = try NotePatterns(json: NotePatterns.test.json())
        #expect(read == NotePatterns.test)
        for operation in Composer.SetOperation.allCases {
            #expect(read.durations[operation]?.elements == NotePatterns.test.durations[operation]?.elements)
            #expect(read.intervals[operation]?.elements == NotePatterns.test.intervals[operation]?.elements)
        }
    }

    /// The test patterns hold every operation, and span D2 to E3.
    @Test func testFixture() {
        #expect(NotePatterns.test.vectorWidth == 3)
        #expect(Set(NotePatterns.test.durations.keys) == Set(Composer.SetOperation.allCases))
        #expect(NotePatterns.test.lowestPitch == .d2)
        #expect(NotePatterns.test.highestPitch == .e3)
    }

    /// Empty sets are left out, as though the operation had made nothing.
    @Test func testLeavesOutEmptySets() {
        let patterns = NotePatterns(vectorWidth: 1, pitches: [.c3],
                                    durations: [.union: [Vector([.crotchet], weight: 1)], .intersection: []],
                                    intervals: [.union: [Vector([.level], weight: 1)]])
        #expect(Array(patterns.durations.keys) == [.union])
    }

    /// A damaged file is reported rather than stopping the app.
    @Test(arguments: [
        #"{"version": 2, "vectorWidth": 1, "pitches": [60], "durations": {}, "intervals": {}}"#,
        #"{"version": 1, "vectorWidth": 1, "pitches": [], "durations": {}, "intervals": {}}"#,
        #"{"version": 1, "vectorWidth": 2, "pitches": [60], "durations": {"union": [{"elements": [1000000], "weight": 1}]}, "intervals": {}}"#,
        #"{"version": 1, "vectorWidth": 1, "pitches": [60], "durations": {"unknown": []}, "intervals": {}}"#,
    ])
    func testRejectsDamagedJSON(json: String) {
        #expect(throws: DecodingError.self) {
            try NotePatterns(json: Data(json.utf8))
        }
    }
}
