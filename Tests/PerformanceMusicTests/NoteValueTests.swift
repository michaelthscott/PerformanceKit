//
//  NoteValueTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 08/02/2024.
//

import Testing
@testable import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

struct NoteValueTests {

    @Test func testNoteValue() {
        #expect(NoteValue.randomValue.rawValue <= 127)
    }

    /// Every MIDI note has a value, named with middle C, MIDI 60, as C3.
    @Test func testEveryMIDINote() {
        #expect(NoteValue.allCases.map(\.rawValue) == Array(0...127))
        #expect(NoteValue.cMinus2.rawValue == 0)
        #expect(NoteValue.d2.rawValue == 50)
        #expect(NoteValue.c3.rawValue == 60)
        #expect(NoteValue.g8.rawValue == 127)
    }
}
