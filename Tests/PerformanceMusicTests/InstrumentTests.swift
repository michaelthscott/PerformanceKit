//
//  InstrumentTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 05/12/2023.
//

import Testing
@testable import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

final class InstrumentTests {
    @Test func testName() {
        #expect(Instrument(program: .clarinet).program == .clarinet)
    }

    @Test func testInstruments() {
        #expect(Instrument(program: .clarinet).program == .clarinet)
        #expect(Instrument(program: .bassoon).program == .bassoon)
    }
}
