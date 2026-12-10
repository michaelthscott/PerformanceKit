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
}
