//
//  NoteSelection.swift
//  PerformanceKit
//
//  Created by Michael Scott on 01/11/2026.
//

import PerformanceUtilities

/// How an instrument's notes are selected: from patterns of intervals and durations of a given
/// width taken from some tunes, combined by some set operations, and played at a tempo.
public struct NoteSelection: Sendable, Hashable {
    /// The tunes the patterns are taken from.
    public var tunes: [Tune]
    /// The number of intervals or durations in each pattern.
    public var vectorWidth: UInt
    /// The ways the tunes' patterns are combined. Each time patterns are chosen, one of the
    /// combinations is picked at random.
    public var operations: [Composer.SetOperation]
    /// How fast the notes are played, in crotchets a minute. At the standard tempo of 60, a
    /// crotchet lasts a second.
    public var tempo: Double

    public init(tunes: [Tune],
                vectorWidth: UInt = 3,
                operations: [Composer.SetOperation] = Composer.SetOperation.allCases,
                tempo: Double = NoteDuration.standardTempo) {
        self.tunes = tunes
        self.vectorWidth = vectorWidth
        self.operations = operations
        self.tempo = tempo
    }
}
