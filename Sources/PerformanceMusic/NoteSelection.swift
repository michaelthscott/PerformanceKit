//
//  NoteSelection.swift
//  PerformanceKit
//
//  Created by Michael Scott on 01/11/2026.
//

import PerformanceUtilities

/// How an instrument's notes are selected: from note patterns, combined by some set operations, and
/// played at a tempo.
public struct NoteSelection: Sendable, Hashable {
    /// The patterns the notes are selected from.
    public var patterns: NotePatterns
    /// The ways the tunes' patterns were combined that are used. Each time patterns are chosen, one
    /// of the combinations is picked at random.
    public var operations: [Composer.SetOperation]
    /// How fast the notes are played, in crotchets a minute. At the standard tempo of 60, a
    /// crotchet lasts a second.
    public var tempo: Double

    public init(patterns: NotePatterns,
                operations: [Composer.SetOperation] = Composer.SetOperation.allCases,
                tempo: Double = NoteDuration.standardTempo) {
        self.patterns = patterns
        self.operations = operations
        self.tempo = tempo
    }
}
