//
//  TestPatterns.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 05/12/2023.
//

import Foundation
@testable import PerformanceMusic
import PerformanceUtilities

extension NotePatterns {
    /// Patterns three wide from two tunes, combined in every way, as the `performance-patterns` tool
    /// wrote them. The tunes themselves aren't kept.
    static let test: NotePatterns = {
        guard let url = Bundle.module.url(forResource: "TestPatterns", withExtension: "json") else {
            fatalError("No TestPatterns.json in the test bundle")
        }
        do {
            return try NotePatterns(contentsOf: url)
        } catch {
            fatalError("Couldn't read TestPatterns.json: \(error)")
        }
    }()
}

extension NoteSelection {
    /// The test patterns, combined in every way.
    static let standard = NoteSelection(patterns: .test)
}

/// The instruments the tests play, each its program's own.
extension Instrument {
    static let violin = Instrument(program: .violin)
    static let viola = Instrument(program: .viola)
    static let cello = Instrument(program: .cello)
    static let electricPiano1 = Instrument(program: .electricPiano1)
}
