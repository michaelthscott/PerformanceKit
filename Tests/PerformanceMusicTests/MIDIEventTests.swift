//
//  MIDIEventTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 23/10/2026.
//

import Testing
@testable import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

struct MIDIEventTests {

    @Test func testStatusBytes() {
        #expect(MIDIEvent.on.rawValue == 0x90)
        #expect(MIDIEvent.off.rawValue == 0x80)
    }

}
