//
//  AssignmentTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 08/02/2024.
//

import Testing
@testable import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

struct AssignmentTests {
    let instrument: Instrument!
    let cycle: Cycle<Note>!
    let assignment: Assignment!
    
    init() async throws {
        instrument = Instrument(program: .accordion)
        cycle = Cycle(elements: [Note(value: .a2, duration: .quaver), Note(value: .a3, duration: .crotchet), Note(value: .b2, duration: .quaver)])
        assignment = Assignment(instrument: instrument, notes: cycle)
    }
    
    @Test func testAssignment() async throws {
        #expect(assignment.instrument == instrument)
        #expect(assignment.notes == cycle)
    }

}
