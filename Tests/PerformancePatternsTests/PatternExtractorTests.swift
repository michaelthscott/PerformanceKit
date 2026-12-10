//
//  PatternExtractorTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 10/12/2026.
//

import Foundation
import Testing
@testable import PerformancePatterns
import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

struct PatternExtractorTests {
    /// A tune that wanders by steps of up to three semitones around G2, in quavers and crotchets,
    /// so that its patterns repeat and branch as a real tune's do.
    static func wanderingTune(_ title: String, length: Int, seed: UInt64) -> Tune {
        var generator = SeededRandomNumberGenerator(seed: seed)
        var pitch = Int(NoteValue.g2.rawValue)
        var notes: [Note] = []
        for _ in 0..<length {
            pitch = min(max(pitch + Int.random(in: -3...3, using: &generator), 48), 66)
            let duration: NoteDuration = Bool.random(using: &generator) ? .quaver : .crotchet
            notes.append(Note(value: NoteValue(rawValue: UInt8(pitch))!, duration: duration))
        }
        return Tune(title, Cycle(elements: notes))
    }

    /// A tune whose every interval differs, so that each of its patterns can only follow one other
    /// and the whole tune could be rebuilt from them.
    static let unmistakableTune: Tune = {
        var pitch = 55
        var notes = [Note(value: NoteValue(rawValue: UInt8(pitch))!, duration: .crotchet)]
        for step in 1...9 {
            pitch += step.isMultiple(of: 2) ? -step : step
            notes.append(Note(value: NoteValue(rawValue: UInt8(pitch))!, duration: .crotchet))
        }
        return Tune("Unmistakable", Cycle(elements: notes))
    }()

    static let tunes = [wanderingTune("First", length: 60, seed: 1), wanderingTune("Second", length: 60, seed: 2)]

    static func intervals(of tune: Tune) -> [NoteInterval] {
        zip(tune.notes.elements, tune.notes.elements.dropFirst()).map { NoteInterval(from: $0, to: $1) }
    }

    // MARK: - Combining

    /// The tunes' patterns are combined as the sets' own operations combine them.
    @Test func testCombinesAsTheSetOperationsDo() {
        let (first, second) = (Self.tunes[0], Self.tunes[1])
        let durations = (first.noteDurationVectors(width: 3), second.noteDurationVectors(width: 3))
        let intervals = (first.noteIntervalVectors(width: 3), second.noteIntervalVectors(width: 3))
        #expect(PatternExtractor.durations(from: Self.tunes, using: .union, width: 3) == durations.0.union(durations.1))
        #expect(PatternExtractor.durations(from: Self.tunes, using: .intersection, width: 3) == durations.0.intersection(durations.1))
        #expect(PatternExtractor.intervals(from: Self.tunes, using: .symmetricDifference, width: 3) == intervals.0.symmetricDifference(intervals.1))
    }

    @Test func testCoarsensWeights() {
        #expect([0, 1, 2, 3, 4, 10].map(PatternExtractor.coarsened) == [1, 1, 2, 2, 3, 3])
    }

    // MARK: - Hiding

    /// With all of its patterns, a tune whose intervals all differ can be rebuilt from end to end.
    @Test func testCheckFindsAWholeTune() throws {
        let intervals = Self.intervals(of: Self.unmistakableTune)
        let patterns = Set(ReconstructionCheck.windows(of: intervals, width: 3))
        let run = try #require(ReconstructionCheck.longestRun(in: [intervals], width: 3, patterns: patterns, notesBeyondElements: 1))
        #expect(run.notes == 10)
        #expect(run.windows == 0...6)
    }

    /// A step is forced if only one pattern can follow, or only one can come before, so the run
    /// breaks only where the chain branches both ways.
    @Test func testCheckBreaksAtBranches() throws {
        let sequence = [1, 2, 3, 4, 5]
        var patterns = Set(ReconstructionCheck.windows(of: sequence, width: 3))
        func longest() throws -> Int {
            try #require(ReconstructionCheck.longestRun(in: [sequence], width: 3, patterns: patterns, notesBeyondElements: 0)).notes
        }
        #expect(try longest() == 5)
        // Another pattern can follow [2, 3, 4], but [3, 4, 5] can still only come after it.
        patterns.insert([3, 4, 9])
        #expect(try longest() == 5)
        // Now another pattern can come before [3, 4, 5] too.
        patterns.insert([7, 3, 4])
        #expect(try longest() == 4)
    }

    /// A pattern that repeats itself tells only that something repeats, so it doesn't carry a run on.
    @Test func testCheckSkipsRepeats() throws {
        let durations = Self.unmistakableTune.notes.elements.map(\.duration)
        let patterns = Set(ReconstructionCheck.windows(of: durations, width: 3))
        let run = try #require(ReconstructionCheck.longestRun(in: [durations], width: 3, patterns: patterns, notesBeyondElements: 0))
        #expect(patterns.count == 1)
        #expect(run.notes == 3)
    }

    /// Extraction drops patterns from a tune that could otherwise be rebuilt, until no run is too long.
    @Test func testBreaksUpAnUnmistakableTune() throws {
        var generator = SeededRandomNumberGenerator(seed: 5)
        let extraction = try PatternExtractor(vectorWidth: 3).extract(from: [Self.unmistakableTune], using: &generator)
        #expect(extraction.report.intervals.longestRunBefore == 10)
        #expect(extraction.report.intervals.longestRunAfter <= 7)
        #expect(extraction.report.intervals.dropped > 0)
        #expect(extraction.report.isWithinLimit)
    }

    /// Checked independently, the patterns written can't rebuild any tune further than allowed.
    @Test(arguments: [2, 3, 4] as [UInt])
    func testExtractedPatternsHideTheTunes(width: UInt) throws {
        var generator = SeededRandomNumberGenerator(seed: 11)
        let extractor = PatternExtractor(vectorWidth: width)
        let extraction = try extractor.extract(from: Self.tunes, using: &generator)
        #expect(extraction.report.isWithinLimit)
        let patterns = extraction.patterns
        let intervals = Set(patterns.intervals.values.flatMap { $0.weightedElements.map(\.elements) })
        let durations = Set(patterns.durations.values.flatMap { $0.weightedElements.map(\.elements) })
        let intervalRun = ReconstructionCheck.longestRun(in: Self.tunes.map(Self.intervals), width: Int(width), patterns: intervals, notesBeyondElements: 1)
        let durationRun = ReconstructionCheck.longestRun(in: Self.tunes.map { $0.notes.elements.map(\.duration) }, width: Int(width), patterns: durations, notesBeyondElements: 0)
        #expect(intervalRun?.notes ?? 0 <= extractor.maximumRun)
        #expect(durationRun?.notes ?? 0 <= extractor.maximumRun)
    }

    /// Each set is sorted, with weights of 1 to 3, and the pitches run from the most to the least frequent.
    @Test func testPatternsAreCanonical() throws {
        let patterns = try PatternExtractor().extract(from: Self.tunes).patterns
        for set in patterns.durations.values {
            #expect(set.elements == set.elements.sorted())
            #expect(set.elements.allSatisfy { (1...3).contains($0.weight) })
        }
        for set in patterns.intervals.values {
            #expect(set.elements == set.elements.sorted())
            #expect(set.elements.allSatisfy { (1...3).contains($0.weight) })
        }
        let values = Self.tunes.flatMap { $0.notes.elements.map(\.value) }
        #expect(patterns.pitches == Cycle(elements: values).elementsByFrequency)
    }

    /// The JSON names no tune.
    @Test func testJSONHoldsNoTitles() throws {
        let json = String(decoding: try PatternExtractor().extract(from: Self.tunes).patterns.json(), as: UTF8.self)
        #expect(!json.contains("First") && !json.contains("Second"))
    }

    /// The same tunes and seed give the same patterns.
    @Test func testSeededExtractionRepeats() throws {
        var first = SeededRandomNumberGenerator(seed: 3)
        var second = SeededRandomNumberGenerator(seed: 3)
        let extractor = PatternExtractor()
        #expect(try extractor.extract(from: [Self.unmistakableTune], using: &first).patterns
                == extractor.extract(from: [Self.unmistakableTune], using: &second).patterns)
    }

    /// Only the operations asked for are kept.
    @Test func testKeepsOnlyTheOperations() throws {
        let patterns = try PatternExtractor(operations: [.union]).extract(from: Self.tunes).patterns
        #expect(Array(patterns.durations.keys) == [.union])
        #expect(Array(patterns.intervals.keys) == [.union])
    }

    /// A composer composes from the extracted patterns, within their pitches.
    @Test func testComposesFromExtractedPatterns() throws {
        let patterns = try PatternExtractor().extract(from: Self.tunes).patterns
        var composer = Composer(patterns: patterns)
        let assignment = composer.composeAssignment(instrument: Instrument(program: .viola), duration: .seconds(20))
        #expect(!assignment.notes.elements.isEmpty)
        #expect(assignment.notes.elements.allSatisfy { patterns.lowestPitch <= $0.value && $0.value <= patterns.highestPitch })
    }

    // MARK: - Mistakes

    @Test func testMistakes() {
        #expect(throws: PatternExtractorError.noTunes) { try PatternExtractor().extract(from: []) }
        #expect(throws: PatternExtractorError.zeroWidth) { try PatternExtractor(vectorWidth: 0, maximumRun: 5).extract(from: Self.tunes) }
        #expect(throws: PatternExtractorError.maximumRunTooShort(maximumRun: 3, minimum: 4)) {
            try PatternExtractor(vectorWidth: 3, maximumRun: 3).extract(from: Self.tunes)
        }
        let short = Tune("Short", [Note(value: .c3, duration: .crotchet), Note(value: .d3, duration: .crotchet)])
        #expect(throws: PatternExtractorError.tunesTooShort(width: 3)) { try PatternExtractor().extract(from: [short]) }
    }
}
