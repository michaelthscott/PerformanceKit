//
//  StyleComposerTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 12/12/2026.
//

import Testing
@testable import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

/// Composing in a style: in key, calm, pausing and repeating as the tunes do.
struct StyleComposerTests {
    /// The test patterns with a style in C major that pauses with a crotchet rest every six notes.
    static let patterns = NotePatterns.test.with(style: NotePatternsTests.style)

    static func assignment(seed: UInt64, instrument: Instrument = .viola, duration: Duration = .seconds(60)) -> (Composer, Assignment) {
        var composer = Composer(patterns: patterns)
        var generator = SeededRandomNumberGenerator(seed: seed)
        let assignment = composer.composeAssignment(instrument: instrument, duration: duration, using: &generator)
        return (composer, assignment)
    }

    /// Almost every note is in the scale. A note outside it has only a slim chance.
    @Test func testStaysInTheScale() throws {
        let scale: Set = [0, 2, 4, 5, 7, 9, 11]
        var inScale = 0
        var total = 0
        for seed in 0..<10 {
            let (composer, assignment) = Self.assignment(seed: UInt64(seed))
            let tonic = try #require(composer.tonality).tonic
            #expect(tonic == 0)
            for note in assignment.notes.elements where !note.isRest {
                total += 1
                if scale.contains((Int(note.value.rawValue) - tonic + 120) % 12) {
                    inScale += 1
                }
            }
        }
        #expect(Double(inScale) / Double(total) > 0.95)
    }

    /// Every instrument the composer composes for plays in the key it chose first.
    @Test func testKeepsOneTonalityForEveryInstrument() throws {
        var composer = Composer(patterns: Self.patterns)
        var generator = SeededRandomNumberGenerator(seed: 9)
        _ = composer.composeAssignment(instrument: .violin, duration: .seconds(10), using: &generator)
        let chosen = try #require(composer.tonality)
        _ = composer.composeAssignment(instrument: .cello, duration: .seconds(10), using: &generator)
        #expect(composer.tonality == chosen)
    }

    /// The melody rests about as often as the tunes do, for as long, after the notes they rest on.
    @Test func testPausesWithRests() {
        let (_, assignment) = Self.assignment(seed: 4)
        let notes = assignment.notes.elements
        let rests = notes.indices.filter { notes[$0].isRest }
        #expect(!rests.isEmpty)
        #expect(rests.allSatisfy { notes[$0].duration == .crotchet })
        // Six notes are played between one rest and the next.
        let gaps = zip(rests, rests.dropFirst()).map { $1 - $0 - 1 }
        #expect(gaps.allSatisfy { $0 == 6 })
        // A rest keeps the pitch of the note before it, so the melody carries on from there.
        #expect(rests.allSatisfy { $0 == 0 || notes[$0].value == notes[$0 - 1].value })
        // The notes before the rests are mostly ones the tunes rest on: the home note, 3rd and 5th.
        let restingDegrees = rests.filter { $0 > 0 }.map { Int(notes[$0 - 1].value.rawValue) % 12 }
        let stable = restingDegrees.filter { [0, 4, 7].contains($0) }
        #expect(Double(stable.count) / Double(restingDegrees.count) > 0.8)
    }

    /// Without pauses in the style, the melody never rests.
    @Test func testNoPausesWithoutThem() throws {
        let style = NotePatternsTests.style
        let group = style.groups[0]
        let calm = MelodicStyle(groups: [MelodicStyle.Group(mood: group.mood, tuneCount: 1, homeNotes: group.homeNotes, degrees: group.degrees,
                                                            transitions: group.transitions, reversals: group.reversals, register: group.register,
                                                            pauses: nil, repetition: group.repetition)])
        var composer = Composer(patterns: NotePatterns.test.with(style: calm))
        var generator = SeededRandomNumberGenerator(seed: 2)
        let assignment = composer.composeAssignment(instrument: .viola, duration: .seconds(30), using: &generator)
        #expect(assignment.notes.elements.allSatisfy { !$0.isRest })
    }

    /// The melody lasts at least as long as asked, counting its rests.
    @Test func testFillsTheDuration() {
        let (_, assignment) = Self.assignment(seed: 6, duration: .seconds(20))
        let total = assignment.notes.elements.reduce(Duration.zero) { $0 + $1.duration.duration }
        #expect(total >= .seconds(20))
    }

    /// An instrument with a range is kept within it.
    @Test func testKeepsWithinTheRange() {
        let flute = Instrument(name: "Flute", program: .flute, range: NoteValue.c4...NoteValue.c6)
        let (_, assignment) = Self.assignment(seed: 8, instrument: flute)
        #expect(assignment.notes.elements.allSatisfy { (NoteValue.c4 ... NoteValue.c6).contains($0.value) })
    }

    /// The same seed composes the same melody.
    @Test func testSeededAssignmentsRepeat() {
        #expect(Self.assignment(seed: 12).1.notes.elements == Self.assignment(seed: 12).1.notes.elements)
    }

    /// With every motif repeated, the melody is mostly made of the same few moves.
    @Test func testRepeatsItsOwnMotifs() {
        let style = NotePatternsTests.style
        let group = style.groups[0]
        func distinctMotifs(repetition: Int) -> Int {
            let repetitive = MelodicStyle(groups: [MelodicStyle.Group(mood: group.mood, tuneCount: 1, homeNotes: group.homeNotes, degrees: group.degrees,
                                                                      transitions: group.transitions, reversals: group.reversals, register: group.register,
                                                                      pauses: nil, repetition: repetition)])
            var composer = Composer(patterns: NotePatterns.test.with(style: repetitive))
            var generator = SeededRandomNumberGenerator(seed: 1)
            let notes = composer.composeAssignment(instrument: .viola, duration: .seconds(60), using: &generator).notes.elements
            let durations = notes.map(\.duration)
            return Set(durations.slices(width: 3).map(Array.init)).count
        }
        #expect(distinctMotifs(repetition: 95) < distinctMotifs(repetition: 0))
    }

    /// The composer picks among the groups and their home notes.
    @Test func testChoosesTonalitiesInProportion() throws {
        let group = NotePatternsTests.style.groups[0]
        let dark = MelodicStyle.Group(mood: .dark, tuneCount: 1, homeNotes: [0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0], degrees: group.degrees,
                                      transitions: group.transitions, reversals: group.reversals, register: group.register,
                                      pauses: nil, repetition: 0)
        let patterns = NotePatterns.test.with(style: MelodicStyle(groups: [group, dark]))
        var seen: Set<Composer.Tonality> = []
        for seed in 0..<40 {
            var composer = Composer(patterns: patterns)
            var generator = SeededRandomNumberGenerator(seed: UInt64(seed))
            _ = composer.composeAssignment(instrument: .viola, duration: .seconds(1), using: &generator)
            seen.insert(try #require(composer.tonality))
        }
        #expect(seen == [Composer.Tonality(group: 0, tonic: 0), Composer.Tonality(group: 1, tonic: 9)])
    }

    /// Without a style, there's no tonality.
    @Test func testNoTonalityWithoutAStyle() {
        var composer = Composer(selection: .standard)
        _ = composer.composeAssignment(instrument: .viola, duration: .seconds(1))
        #expect(composer.tonality == nil)
    }
}
