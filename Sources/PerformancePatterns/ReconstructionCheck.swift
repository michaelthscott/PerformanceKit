//
//  ReconstructionCheck.swift
//  PerformanceKit
//
//  Created by Michael Scott on 10/12/2026.
//

import PerformanceUtilities

/// Finds how much of a tune someone holding its patterns could rebuild for certain.
///
/// Patterns are overlapping windows of a tune's intervals or durations, so they chain: a window
/// `[a, b, c]` can be followed by any window that starts `[b, c]`. Where only one window can follow,
/// or only one can come before, the chain is forced, and someone could follow it back through the
/// tune. The check finds the longest stretch of a tune whose windows are all among the patterns and
/// every step between them forced.
///
/// This is a conservative measure of what's certain, not of what could be guessed: where a chain
/// branches, someone who knows the style might still pick the right branch.
public enum ReconstructionCheck {
    /// A stretch of a tune's windows that can be rebuilt for certain.
    public struct Run: Sendable, Hashable {
        /// The index of the sequence, among those checked, that the run is in.
        public let sequence: Int
        /// The indices of the windows in the run.
        public let windows: ClosedRange<Int>
        /// The number of notes the run spans.
        public let notes: Int
    }

    /// The windows of the sequence of the width, in order.
    public static func windows<Element>(of sequence: [Element], width: Int) -> [[Element]] {
        sequence.slices(width: UInt(width)).map(Array.init)
    }

    /// The longest run in any of the sequences that can be rebuilt for certain from the patterns.
    /// - Parameters:
    ///   - sequences: The tunes' intervals or durations, one sequence for each tune.
    ///   - width: The width of the patterns.
    ///   - patterns: The patterns someone holds.
    ///   - notesBeyondElements: How many more notes a run spans than it has elements: 1 for
    ///     intervals, which lie between notes, and 0 for durations, which belong to them.
    /// - Returns: The longest run, or `nil` if none of the windows are among the patterns.
    public static func longestRun<Element: Hashable>(in sequences: [[Element]], width: Int, patterns: Set<[Element]>, notesBeyondElements: Int) -> Run? {
        // How many patterns start, and end, with each overlap of width - 1 elements.
        var starting: [ArraySlice<Element>: Int] = [:]
        var ending: [ArraySlice<Element>: Int] = [:]
        for pattern in patterns {
            starting[pattern.dropLast(), default: 0] += 1
            ending[pattern.dropFirst(), default: 0] += 1
        }
        var longest: Run?
        for (index, sequence) in sequences.enumerated() {
            var start: Int?
            var previous: [Element]?
            for (position, window) in windows(of: sequence, width: width).enumerated() {
                defer { previous = window }
                guard patterns.contains(window) else {
                    start = nil
                    continue
                }
                if let runStart = start, position > 0 {
                    // The step from the previous window is forced if only one pattern can follow it,
                    // or only one can come before this window. A window that repeats the one before,
                    // as in a run of quavers, tells only that something repeats, not how many times,
                    // so it doesn't carry the run on.
                    let overlap = window.dropLast()
                    let forced = window != previous && (starting[overlap] == 1 || ending[overlap] == 1)
                    start = forced ? runStart : position
                } else {
                    start = position
                }
                guard let runStart = start else { continue }
                let notes = position - runStart + width + notesBeyondElements
                if notes > longest?.notes ?? 0 {
                    longest = Run(sequence: index, windows: runStart...position, notes: notes)
                }
            }
        }
        return longest
    }
}
