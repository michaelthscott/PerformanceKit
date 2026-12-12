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
        #"{"version": 3, "vectorWidth": 1, "pitches": [60], "durations": {}, "intervals": {}}"#,
        #"{"version": 2, "vectorWidth": 1, "pitches": [60], "durations": {}, "intervals": {}, "style": {"groups": []}}"#,
        #"{"version": 1, "vectorWidth": 1, "pitches": [], "durations": {}, "intervals": {}}"#,
        #"{"version": 1, "vectorWidth": 2, "pitches": [60], "durations": {"union": [{"elements": [1000000], "weight": 1}]}, "intervals": {}}"#,
        #"{"version": 1, "vectorWidth": 1, "pitches": [60], "durations": {"unknown": []}, "intervals": {}}"#,
    ])
    func testRejectsDamagedJSON(json: String) {
        #expect(throws: DecodingError.self) {
            try NotePatterns(json: Data(json.utf8))
        }
    }

    // MARK: - Style

    /// A style with one bright group in C, using the notes of the C major scale.
    static let style: MelodicStyle = {
        let scale = [9, 0, 5, 0, 7, 6, 0, 8, 0, 4, 0, 3]
        return MelodicStyle(groups: [
            MelodicStyle.Group(mood: .bright,
                               tuneCount: 2,
                               homeNotes: [2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
                               degrees: scale,
                               transitions: Array(repeating: scale, count: 12),
                               reversals: [40, 50, 70],
                               register: MelodicStyle.Register(centre: 50, spread: 25),
                               pauses: MelodicStyle.Pauses(kind: .rests,
                                                           spacing: [MelodicStyle.Share(value: 6, weight: 9)],
                                                           lengths: [MelodicStyle.Share(value: .crotchet, weight: 9)],
                                                           degrees: [9, 0, 0, 0, 3, 0, 0, 5, 0, 0, 0, 0]),
                               repetition: 30),
        ])
    }()

    /// Patterns without a style are written as version 1, which older kits read; with one, as version 2.
    @Test func testWritesTheLowestVersionThatHoldsThem() throws {
        let plain = try JSONSerialization.jsonObject(with: NotePatterns.test.json()) as? [String: Any]
        #expect(plain?["version"] as? Int == 1)
        #expect(plain?["style"] == nil)
        let styled = try JSONSerialization.jsonObject(with: NotePatterns.test.with(style: Self.style).json()) as? [String: Any]
        #expect(styled?["version"] as? Int == 2)
    }

    /// A style is read back as it was written.
    @Test func testStyleRoundTrip() throws {
        let patterns = NotePatterns.test.with(style: Self.style)
        let read = try NotePatterns(json: patterns.json())
        #expect(read == patterns)
        #expect(read.style == Self.style)
    }

    /// A style of the wrong shape is reported rather than composed from.
    @Test func testRejectsADamagedStyle() throws {
        let patterns = NotePatterns.test.with(style: Self.style)
        var object = try #require(JSONSerialization.jsonObject(with: patterns.json()) as? [String: Any])
        var style = try #require(object["style"] as? [String: Any])
        var groups = try #require(style["groups"] as? [[String: Any]])
        groups[0]["degrees"] = [1, 2, 3]
        style["groups"] = groups
        object["style"] = style
        let damaged = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) {
            try NotePatterns(json: damaged)
        }
    }

    /// Weights put the largest proportion at the top and round rare ones away; percentages round to their step.
    @Test func testRounding() {
        #expect(MelodicStyle.weights([0.5, 0.25, 0.01, 0]) == [9, 5, 0, 0])
        #expect(MelodicStyle.weights([0, 0]) == [0, 0])
        #expect(MelodicStyle.percentage(0.437, step: 10) == 40)
        #expect(MelodicStyle.percentage(0.437, step: 5) == 45)
        #expect(MelodicStyle.percentage(1.2, step: 5) == 100)
    }
}
