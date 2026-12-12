//
//  NoveltyCheck.swift
//  PerformanceKit
//
//  Created by Michael Scott on 12/12/2026.
//

import PerformanceMusic
import PerformanceUtilities

/// Checks that melodies composed from some patterns don't reproduce the tunes the patterns came from.
///
/// It composes melodies as an app would, and finds the longest stretch any of them shares with a
/// tune. A stretch is shared when its notes move by the same intervals with the same durations, in
/// whatever key, so a tune played higher or lower still counts. Rests are ignored.
public enum NoveltyCheck {
    /// What the check found.
    public struct Result: Sendable, Hashable {
        /// The number of melodies composed.
        public let melodies: Int
        /// The most notes in a row any melody shares with any tune.
        public let longestSharedRun: Int
        /// The most notes in a row a melody may share with a tune.
        public let maximumRun: Int
        /// The number of melodies that share more than the maximum.
        public let melodiesOverLimit: Int

        /// Whether no melody shares more than the maximum.
        public var isWithinLimit: Bool {
            melodiesOverLimit == 0
        }
    }

    /// One move of a melody: the semitones to a note, and how long that note lasts.
    struct Step: Hashable {
        let semitones: Int
        let duration: NoteDuration
    }

    /// Composes melodies from the patterns and finds how much of the tunes they reproduce.
    /// - Parameters:
    ///   - patterns: The patterns to compose from.
    ///   - tunes: The tunes they came from.
    ///   - maximumRun: The most notes in a row a melody may share with a tune.
    ///   - melodies: How many melodies to compose. Each has a composer of its own, so they range
    ///     over the keys a performance might choose.
    ///   - duration: How long each melody lasts.
    ///   - generator: The random number generator the melodies are composed with.
    public static func check<T: RandomNumberGenerator>(patterns: NotePatterns,
                                                       tunes: [Tune],
                                                       maximumRun: Int,
                                                       melodies: Int = 200,
                                                       duration: Duration = .seconds(30),
                                                       using generator: inout T) -> Result {
        let tuneSteps = tunes.map { steps(of: $0.soundingNotes.elements) }
        let instrument = Instrument(name: "Novelty check", program: .violin)
        var longest = 0
        var overLimit = 0
        for _ in 0..<melodies {
            var composer = Composer(patterns: patterns)
            let melody = composer.composeAssignment(instrument: instrument, duration: duration, using: &generator)
            let melodySteps = steps(of: melody.notes.elements.filter { !$0.isRest })
            let shared = tuneSteps.map { longestCommonRun(melodySteps, $0) }.max() ?? 0
            // A run of moves spans one more note than it has moves.
            let notes = shared > 0 ? shared + 1 : 0
            longest = max(longest, notes)
            if notes > maximumRun {
                overLimit += 1
            }
        }
        return Result(melodies: melodies, longestSharedRun: longest, maximumRun: maximumRun, melodiesOverLimit: overLimit)
    }

    /// The moves between the notes.
    static func steps(of notes: [Note]) -> [Step] {
        zip(notes, notes.dropFirst()).map { Step(semitones: Int($1.value.rawValue) - Int($0.value.rawValue), duration: $1.duration) }
    }

    /// The length of the longest stretch of elements the two lists share, in the same order.
    static func longestCommonRun<Element: Equatable>(_ first: [Element], _ second: [Element]) -> Int {
        guard !first.isEmpty, !second.isEmpty else { return 0 }
        // The run ending at each element of the second list, for the previous element of the first.
        var previous = [Int](repeating: 0, count: second.count + 1)
        var longest = 0
        for element in first {
            var current = [Int](repeating: 0, count: second.count + 1)
            for (index, other) in second.enumerated() where element == other {
                current[index + 1] = previous[index] + 1
                longest = max(longest, current[index + 1])
            }
            previous = current
        }
        return longest
    }
}
