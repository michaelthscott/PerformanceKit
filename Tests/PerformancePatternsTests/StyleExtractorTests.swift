//
//  StyleExtractorTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 12/12/2026.
//

import Foundation
import Testing
@testable import PerformancePatterns
import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

struct StyleExtractorTests {
    /// A tune up and down a major scale from its home note, ending on the home note.
    static func majorScaleTune(from tonic: Int, title: String = "Scale") -> Tune {
        let steps = [0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2, 0]
        let notes = steps.map { Note(value: NoteValue(rawValue: UInt8(tonic + $0))!, duration: .crotchet) }
        return Tune(title, Cycle(elements: notes))
    }

    /// A tune up and down a natural minor scale from its home note, lingering on the home note.
    static func minorScaleTune(from tonic: Int) -> Tune {
        let steps = [0, 2, 3, 5, 7, 8, 10, 12, 10, 8, 7, 5, 3, 2, 0]
        var notes = steps.map { Note(value: NoteValue(rawValue: UInt8(tonic + $0))!, duration: .crotchet) }
        notes[0] = Note(value: notes[0].value, duration: .minim)
        notes[notes.count - 1] = Note(value: notes[notes.count - 1].value, duration: .minim)
        return Tune("Minor", Cycle(elements: notes))
    }

    /// The first group of the tunes' style.
    static func group(_ tunes: [Tune]) throws -> MelodicStyle.Group {
        try #require(StyleExtractor().extract(from: tunes)?.groups.first)
    }

    /// Where the first group of the tunes' style pauses.
    static func pauses(_ tunes: [Tune]) throws -> MelodicStyle.Pauses {
        try #require(group(tunes).pauses)
    }

    // MARK: - Keys

    @Test func testInfersMajorKeys() {
        #expect(Self.majorScaleTune(from: 60).inferredKey == Key(tonic: 0, mood: .bright))
        #expect(Self.majorScaleTune(from: 62).inferredKey == Key(tonic: 2, mood: .bright))
        #expect(Self.majorScaleTune(from: 55).inferredKey == Key(tonic: 7, mood: .bright))
    }

    @Test func testInfersMinorKeys() {
        #expect(Self.minorScaleTune(from: 57).inferredKey == Key(tonic: 9, mood: .dark))
        #expect(Self.minorScaleTune(from: 64).inferredKey == Key(tonic: 4, mood: .dark))
    }

    /// A key written in the tune wins over the one worked out.
    @Test func testWrittenKeyWins() {
        var tune = Self.majorScaleTune(from: 60)
        tune.key = Key(tonic: 9, mood: .dark)
        #expect(tune.resolvedKey == Key(tonic: 9, mood: .dark))
    }

    @Test func testKeyDegrees() {
        let key = Key(tonic: 2, mood: .bright)
        #expect(key.degree(of: .d3) == 0)
        #expect(key.degree(of: .c3) == 10)
        #expect(Key(tonic: -1, mood: .dark).tonic == 11)
        #expect(key.description == "D major")
    }

    // MARK: - Measuring and pooling

    /// The same tune in another key has the same style, so tunes in any keys pool together.
    @Test func testStyleIsTheSameInAnyKey() throws {
        let extractor = StyleExtractor()
        let inC = try #require(extractor.extract(from: [Self.majorScaleTune(from: 60)]))
        let inG = try #require(extractor.extract(from: [Self.majorScaleTune(from: 55)]))
        let both = try #require(extractor.extract(from: [Self.majorScaleTune(from: 60), Self.majorScaleTune(from: 55)]))
        let (c, g, pooled) = (inC.groups[0], inG.groups[0], both.groups[0])
        #expect(c.degrees == g.degrees && c.transitions == g.transitions && c.reversals == g.reversals)
        #expect(pooled.degrees == c.degrees && pooled.transitions == c.transitions)
        #expect(pooled.tuneCount == 2)
        #expect(pooled.homeNotes[0] == 1 && pooled.homeNotes[7] == 1)
    }

    /// A major scale uses only the major scale's degrees, and moves only by its steps.
    @Test func testMeasuresTheScale() throws {
        let group = try #require(StyleExtractor().extract(from: [Self.majorScaleTune(from: 60)])).groups[0]
        let scale: Set = [0, 2, 4, 5, 7, 9, 11]
        for degree in 0..<12 {
            #expect((group.degrees[degree] > 0) == scale.contains(degree), "degree \(degree)")
        }
        // The 7th degree only moves on to the home note or back to the 6th.
        let fromSeventh = group.transitions[11]
        #expect(fromSeventh.indices.filter { fromSeventh[$0] > 0 }.sorted() == [0, 9])
        // A scale only turns back once, at the top.
        #expect(group.reversals[0] < 20)
        #expect(group.register.centre >= 25 && group.register.centre <= 75)
    }

    /// Bright and dark tunes are pooled separately, bright first.
    @Test func testSeparatesBrightAndDarkTunes() throws {
        let style = try #require(StyleExtractor().extract(from: [Self.minorScaleTune(from: 57), Self.majorScaleTune(from: 60), Self.majorScaleTune(from: 62)]))
        #expect(style.groups.map(\.mood) == [.bright, .dark])
        #expect(style.groups.map(\.tuneCount) == [2, 1])
        #expect(style.groups[1].degrees[3] > 0 && style.groups[1].degrees[4] == 0)
    }

    @Test func testNoTunesHaveNoStyle() {
        #expect(StyleExtractor().extract(from: []) == nil)
    }

    // MARK: - Pauses

    /// Written rests give how many notes come between them, how long they are, and the notes before them.
    @Test func testMeasuresRests() throws {
        let tune = try Tune(notation: """
            C3 quaver, D3 quaver, E3 quaver, G3 crotchet, rest crotchet,
            E3 quaver, D3 quaver, E3 quaver, C3 crotchet, rest minim, rest crotchet
            """)
        let pauses = try Self.pauses([tune])
        #expect(pauses.kind == .rests)
        #expect(pauses.spacing == [MelodicStyle.Share(value: 4, weight: 9)])
        #expect(Set(pauses.lengths.map(\.value)) == [.crotchet, .minim])
        // The notes before the rests are the home note and the 5th.
        #expect(pauses.degrees[0] > 0 && pauses.degrees[7] > 0)
        #expect(pauses.degrees.indices.filter { pauses.degrees[$0] > 0 }.count == 2)
    }

    /// Without rests, notes much longer than the tune's usual note are where it pauses.
    @Test func testLongNotesArePausesWithoutRests() throws {
        let tune = try Tune(notation: """
            C3 quaver, D3 quaver, E3 quaver, G3 minim,
            E3 quaver, D3 quaver, E3 quaver, C3 minim
            """)
        let pauses = try Self.pauses([tune])
        #expect(pauses.kind == .longNotes)
        #expect(pauses.spacing == [MelodicStyle.Share(value: 3, weight: 9)])
        #expect(pauses.lengths == [MelodicStyle.Share(value: .minim, weight: 9)])
    }

    /// When some tunes have rests, only theirs are used, as they're what was written.
    @Test func testWrittenRestsArePreferred() throws {
        let withRests = try Tune(notation: "C3 quaver, D3 quaver, E3 quaver, rest crotchet, C3 crotchet")
        let without = try Tune(notation: "C3 quaver, D3 quaver, C3 semibreve, E3 quaver")
        let pauses = try Self.pauses([withRests, without])
        #expect(pauses.kind == .rests)
        #expect(pauses.lengths.map(\.value) == [.crotchet])
    }

    @Test func testEvenNotesHaveNoPauses() throws {
        let group = try #require(StyleExtractor().extract(from: [Self.majorScaleTune(from: 60)])).groups[0]
        #expect(group.pauses == nil)
    }

    // MARK: - Repetition

    @Test func testMeasuresRepetition() throws {
        let phrase = "C3 quaver, D3 quaver, E3 quaver, C3 quaver, "
        let repeated = try Tune(notation: String(repeating: phrase, count: 4) + "C3 minim")
        #expect(try Self.group([repeated]).repetition >= 60)
        // A tune whose every move differs repeats nothing.
        #expect(try Self.group([PatternExtractorTests.unmistakableTune]).repetition == 0)
    }

    // MARK: - Rests and patterns

    /// Rests are left out of the patterns, so a tune with rests has the patterns it has without them.
    @Test func testRestsDontChangeThePatterns() throws {
        let with = try Tune(notation: "C3 quaver, rest quaver, D3 crotchet, E3 quaver, rest minim, G3 quaver, C3 crotchet, D3 quaver")
        let without = try Tune(notation: "C3 quaver, D3 crotchet, E3 quaver, G3 quaver, C3 crotchet, D3 quaver")
        #expect(with.noteIntervalVectors(width: 2) == without.noteIntervalVectors(width: 2))
        #expect(with.noteDurationVectors(width: 2) == without.noteDurationVectors(width: 2))
        var first = SeededRandomNumberGenerator(seed: 3)
        var second = SeededRandomNumberGenerator(seed: 3)
        let extractor = PatternExtractor(vectorWidth: 2, maximumRun: 20, includesStyle: false)
        #expect(try extractor.extract(from: [with], using: &first).patterns == extractor.extract(from: [without], using: &second).patterns)
    }

    /// Without the style, patterns are written in the first version of the format.
    @Test func testLeavesOutTheStyle() throws {
        let tunes = [PatternExtractorTests.wanderingTune("First", length: 60, seed: 1)]
        #expect(try PatternExtractor(includesStyle: false).extract(from: tunes).patterns.style == nil)
        #expect(try PatternExtractor().extract(from: tunes).patterns.style != nil)
    }

    // MARK: - Novelty

    @Test func testLongestCommonRun() {
        #expect(NoveltyCheck.longestCommonRun([1, 2, 3, 4, 5], [9, 2, 3, 4, 8]) == 3)
        #expect(NoveltyCheck.longestCommonRun([1, 2], [3, 4]) == 0)
        #expect(NoveltyCheck.longestCommonRun([Int](), [1]) == 0)
    }

    /// A melody is compared by its moves, so a tune played in another key is still found.
    @Test func testStepsIgnoreTheKey() {
        let inC = Self.majorScaleTune(from: 60).notes.elements
        let inG = Self.majorScaleTune(from: 55).notes.elements
        #expect(NoveltyCheck.steps(of: inC) == NoveltyCheck.steps(of: inG))
    }

    /// The check composes the melodies asked for, and reports what they share.
    @Test func testNoveltyCheck() throws {
        let tunes = PatternExtractorTests.tunes
        var generator = SeededRandomNumberGenerator(seed: 5)
        let patterns = try PatternExtractor().extract(from: tunes, using: &generator).patterns
        let result = NoveltyCheck.check(patterns: patterns, tunes: tunes, maximumRun: 7, melodies: 10, duration: .seconds(20), using: &generator)
        #expect(result.melodies == 10)
        #expect(result.maximumRun == 7)
        #expect(result.longestSharedRun >= 2)
        #expect(result.isWithinLimit == (result.melodiesOverLimit == 0))
    }
}
