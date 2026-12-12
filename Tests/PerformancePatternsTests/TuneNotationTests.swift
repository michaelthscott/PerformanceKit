//
//  TuneNotationTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 10/12/2026.
//

import Foundation
import Testing
@testable import PerformancePatterns
import PerformanceMusic
import PerformanceUtilities

struct TuneNotationTests {

    /// Notes are separated by commas or new lines, with comments and blank lines skipped.
    @Test func testReadsNotes() throws {
        let tune = try Tune(notation: """
            // A comment.
            D3 quaver, F#2 dotted crotchet,

            Bb2 Minim // Flat, in any case.
            c-2 SEMIBREVE
            """)
        #expect(tune.notes.elements.map(\.value) == [.d3, .fSharp2, .aSharp2, .cMinus2])
        #expect(tune.notes.elements.map(\.duration) == [.quaver, .dottedCrotchet, .minim, .semibreve])
    }

    /// Middle C, MIDI 60, is C3, and flats and sharps cross octaves where they must.
    @Test func testPitches() throws {
        #expect(try Tune.pitch("C3", line: 1).rawValue == 60)
        #expect(try Tune.pitch("Cb3", line: 1) == .b2)
        #expect(try Tune.pitch("B#2", line: 1) == .c3)
        #expect(try Tune.pitch("G8", line: 1).rawValue == 127)
    }

    /// Every duration can be written by its name, with or without its space.
    @Test func testDurations() throws {
        for duration in NoteDuration.allCases {
            #expect(try Tune.duration(duration.description, line: 1) == duration)
            #expect(try Tune.duration(duration.description.replacingOccurrences(of: " ", with: ""), line: 1) == duration)
        }
    }

    /// Mistakes are reported on the line they're on.
    @Test(arguments: [
        ("D3 quaver\nH3 quaver", 2),
        ("D3", 1),
        ("D3 longa", 1),
        ("D quaver", 1),
        ("A8 quaver", 1),
        ("C-3 quaver", 1),
    ])
    func testMistakes(notation: String, line: Int) {
        let error = #expect(throws: TuneNotationError.self) {
            try Tune(notation: notation)
        }
        #expect(error?.line == line)
    }

    /// A tune with no notes is a mistake in the tune as a whole.
    @Test func testNoNotes() {
        #expect(throws: TuneNotationError(line: nil, message: "Empty has no notes")) {
            try Tune(notation: "// Nothing yet.\n", title: "Empty")
        }
    }

    // MARK: - Rests

    /// A rest is written as `rest` and a duration, and keeps the pitch of the note before it.
    @Test func testReadsRests() throws {
        let tune = try Tune(notation: "D3 quaver, rest crotchet, F#2 quaver, REST dotted minim")
        let notes = tune.notes.elements
        #expect(notes.map(\.isRest) == [false, true, false, true])
        #expect(notes.map(\.duration) == [.quaver, .crotchet, .quaver, .dottedMinim])
        #expect(notes.map(\.value) == [.d3, .d3, .fSharp2, .fSharp2])
        #expect(tune.soundingNotes.elements.map(\.value) == [.d3, .fSharp2])
    }

    /// A rest before any note takes the pitch of the first note, so it doesn't stretch the range.
    @Test func testLeadingRestTakesTheFirstPitch() throws {
        let tune = try Tune(notation: "rest quaver, A2 crotchet")
        #expect(tune.notes.elements.first?.value == .a2)
        #expect(tune.lowestNote.value == .a2 && tune.highestNote.value == .a2)
    }

    /// A tune needs a note that sounds, and a rest needs a duration.
    @Test func testRestMistakes() {
        #expect(throws: TuneNotationError(line: nil, message: "Untitled has no notes")) {
            try Tune(notation: "rest crotchet, rest minim")
        }
        #expect(throws: TuneNotationError.self) {
            try Tune(notation: "D3 quaver, rest")
        }
        #expect(throws: TuneNotationError.self) {
            try Tune(notation: "D3 quaver, rest forever")
        }
    }

    // MARK: - Keys

    /// A key line names the home note, with an optional major or minor, and isn't read as notes.
    @Test func testReadsKeys() throws {
        let tune = try Tune(notation: """
            key: F# minor // The home note.
            D3 quaver
            """)
        #expect(tune.key == Key(tonic: 6, mood: .dark))
        #expect(tune.notes.elements.count == 1)
        #expect(try Tune(notation: "Key: Bb\nD3 quaver").key == Key(tonic: 10, mood: .bright))
        #expect(try Tune(notation: "key: c major\nD3 quaver").key == Key(tonic: 0, mood: .bright))
        #expect(try Tune(notation: "D3 quaver").key == nil)
    }

    /// A key that can't be read is reported on its line.
    @Test(arguments: ["key:", "key: H", "key: D lydian", "key: D# minor extra", "key: Dx"])
    func testKeyMistakes(line: String) {
        #expect {
            try Tune(notation: "D3 quaver\n\(line)")
        } throws: { error in
            (error as? TuneNotationError)?.line == 2
        }
    }

    /// A tune has only one key.
    @Test func testOneKey() {
        #expect(throws: TuneNotationError.self) {
            try Tune(notation: "key: D\nkey: G\nD3 quaver")
        }
    }
}
