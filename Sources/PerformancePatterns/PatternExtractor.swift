//
//  PatternExtractor.swift
//  PerformanceKit
//
//  Created by Michael Scott on 10/12/2026.
//

import PerformanceMusic
import PerformanceUtilities

/// A reason patterns can't be extracted.
public enum PatternExtractorError: Error, CustomStringConvertible, Equatable {
    /// No tunes were given.
    case noTunes
    /// The width is zero, so there would be no patterns.
    case zeroWidth
    /// The longest run allowed is shorter than a single pattern, so every pattern would be dropped.
    case maximumRunTooShort(maximumRun: Int, minimum: Int)
    /// No tune is long enough to make a pattern of the width.
    case tunesTooShort(width: UInt)

    public var description: String {
        switch self {
        case .noTunes:
            "No tunes to extract patterns from"
        case .zeroWidth:
            "The pattern width must be at least 1"
        case .maximumRunTooShort(let maximumRun, let minimum):
            "The longest run allowed, \(maximumRun) notes, must be at least \(minimum), the notes in a single pattern"
        case .tunesTooShort(let width):
            "No tune has enough notes to make patterns \(width) wide"
        }
    }
}

/// How well extracted patterns hide the tunes they came from.
public struct PrivacyReport: Sendable, Hashable {
    /// What happened to one kind of pattern, intervals or durations.
    public struct Patterns: Sendable, Hashable {
        /// The most notes of any tune that could be rebuilt for certain from all its patterns.
        public let longestRunBefore: Int
        /// The most notes of any tune that can be rebuilt for certain from the patterns kept.
        public let longestRunAfter: Int
        /// The number of patterns dropped to break up the runs.
        public let dropped: Int
    }

    /// The number of tunes the patterns came from.
    public let tuneCount: Int
    /// The most notes of a tune that may be rebuilt for certain.
    public let maximumRun: Int
    public let intervals: Patterns
    public let durations: Patterns

    /// Whether no tune's intervals or durations can be rebuilt for certain for more than the maximum run.
    public var isWithinLimit: Bool {
        intervals.longestRunAfter <= maximumRun && durations.longestRunAfter <= maximumRun
    }
}

/// Turns tunes into the ``NotePatterns`` the kit composes from, so that the tunes needn't be shipped.
///
/// The extractor keeps only what the ``Composer`` uses, and makes it hard to rebuild the tunes from:
///
/// - Titles, the order of the notes, and which rhythm went with which pitch are never kept. Pitches
///   are kept only in order of frequency.
/// - The tunes' patterns are combined in each set operation before they're kept, and each set is
///   sorted, so nothing shows which tune a pattern came from.
/// - Each pattern's weight, how often it occurs, is coarsened to 1, 2 or 3. Exact counts would let
///   someone fit the overlapping patterns back together.
/// - While any stretch of a tune longer than ``maximumRun`` notes could still be rebuilt for certain,
///   as ``ReconstructionCheck`` finds, a rare pattern near its middle is dropped.
/// - The tunes' ``MelodicStyle``, worked out by a ``StyleExtractor``, holds only rounded tendencies
///   pooled across the tunes, never an order of notes.
///
/// This makes rebuilding a tune uncertain rather than impossible, and a tune is hidden better among
/// others than alone. The music composed from the patterns keeps the tunes' character, but drifts
/// slightly from what the tunes' exact patterns would give.
public struct PatternExtractor {
    /// The number of intervals or durations in each pattern.
    public var vectorWidth: UInt
    /// The most notes of any tune that may be rebuilt for certain from the patterns.
    public var maximumRun: Int
    /// The set operations whose combinations are kept.
    public var operations: [Composer.SetOperation]
    /// Whether the tunes' style is kept too. Without it, the patterns are written in version 1 of the
    /// format, which older versions of the kit can read, and melodies move by the patterns alone.
    public var includesStyle: Bool

    /// What's extracted: the patterns to ship, and a report on how well they hide the tunes.
    public struct Extraction: Sendable {
        public let patterns: NotePatterns
        public let report: PrivacyReport
    }

    /// The longest run allowed by default: twice the width and one more.
    public static func defaultMaximumRun(width: UInt) -> Int {
        Int(width) * 2 + 1
    }

    /// An extractor of patterns of the width, allowing runs of up to `maximumRun` notes, or
    /// ``defaultMaximumRun(width:)`` if none is given.
    public init(vectorWidth: UInt = 3, maximumRun: Int? = nil, operations: [Composer.SetOperation] = Composer.SetOperation.allCases, includesStyle: Bool = true) {
        self.vectorWidth = vectorWidth
        self.maximumRun = maximumRun ?? Self.defaultMaximumRun(width: vectorWidth)
        self.operations = operations
        self.includesStyle = includesStyle
    }

    /// Extracts the tunes' patterns.
    /// - Parameter generator: Breaks ties between patterns that could equally be dropped.
    /// - Throws: A ``PatternExtractorError`` if there's nothing to extract.
    public func extract<T: RandomNumberGenerator>(from tunes: [Tune], using generator: inout T) throws -> Extraction {
        guard !tunes.isEmpty else { throw PatternExtractorError.noTunes }
        guard vectorWidth > 0 else { throw PatternExtractorError.zeroWidth }
        // A single interval pattern spans one more note than it has intervals.
        let minimum = Int(vectorWidth) + 1
        guard maximumRun >= minimum else {
            throw PatternExtractorError.maximumRunTooShort(maximumRun: maximumRun, minimum: minimum)
        }
        let used = Composer.SetOperation.allCases.filter(operations.contains)
        var durations = Dictionary(uniqueKeysWithValues: used.map { ($0, Self.coarsened(Self.durations(from: tunes, using: $0, width: vectorWidth))) })
        var intervals = Dictionary(uniqueKeysWithValues: used.map { ($0, Self.coarsened(Self.intervals(from: tunes, using: $0, width: vectorWidth))) })
        guard durations.values.contains(where: { !$0.isEmpty }), intervals.values.contains(where: { !$0.isEmpty }) else {
            throw PatternExtractorError.tunesTooShort(width: vectorWidth)
        }

        // Rests are left out, as they are from the patterns.
        let soundingNotes = tunes.map(\.soundingNotes.elements)
        let durationSequences = soundingNotes.map { $0.map(\.duration) }
        let intervalSequences = soundingNotes.map { notes in
            zip(notes, notes.dropFirst()).map { NoteInterval(from: $0, to: $1) }
        }
        let durationReport = breakChains(in: &durations, sequences: durationSequences, notesBeyondElements: 0, using: &generator)
        let intervalReport = breakChains(in: &intervals, sequences: intervalSequences, notesBeyondElements: 1, using: &generator)

        let pitches = Cycle(elements: soundingNotes.flatMap { $0.map(\.value) }).elementsByFrequency
        let patterns = NotePatterns(vectorWidth: vectorWidth,
                                    pitches: pitches,
                                    durations: durations.mapValues(Self.canonical),
                                    intervals: intervals.mapValues(Self.canonical),
                                    style: includesStyle ? StyleExtractor().extract(from: tunes) : nil)
        let report = PrivacyReport(tuneCount: tunes.count, maximumRun: maximumRun, intervals: intervalReport, durations: durationReport)
        return Extraction(patterns: patterns, report: report)
    }

    /// Extracts the tunes' patterns, breaking ties with the system's random number generator.
    public func extract(from tunes: [Tune]) throws -> Extraction {
        var generator = SystemRandomNumberGenerator()
        return try extract(from: tunes, using: &generator)
    }

    // MARK: - Combining

    /// The tunes' duration patterns, combined in the operation, with their exact weights.
    public static func durations(from tunes: [Tune], using operation: Composer.SetOperation, width: UInt) -> NoteDurationVectors {
        combine(tunes.map { $0.noteDurationVectors(width: width) }, using: operation)
    }

    /// The tunes' interval patterns, combined in the operation, with their exact weights.
    public static func intervals(from tunes: [Tune], using operation: Composer.SetOperation, width: UInt) -> NoteIntervalVectors {
        combine(tunes.map { $0.noteIntervalVectors(width: width) }, using: operation)
    }

    private static func combine<Element: WeightedSetElement>(_ sets: [WeightedSet<Element>], using operation: Composer.SetOperation) -> WeightedSet<Element> {
        guard let first = sets.first else { return [] }
        return sets.dropFirst().reduce(into: first) { combined, set in
            switch operation {
            case .union:
                combined.formUnion(set)
            case .intersection:
                combined.formIntersection(set)
            case .symmetricDifference:
                combined.formSymmetricDifference(set)
            }
        }
    }

    // MARK: - Hiding

    /// A weight coarsened to 1 for a pattern that occurs once, 2 for two or three times, and 3 for more.
    public static func coarsened(_ weight: Int) -> Int {
        switch weight {
        case ...1: 1
        case 2...3: 2
        default: 3
        }
    }

    /// The set's patterns with their weights coarsened.
    static func coarsened<Element: Codable & Comparable & Hashable>(_ set: WeightedSet<Vector<Element>>) -> WeightedSet<Vector<Element>> {
        WeightedSet(set.weightedElements.map { Vector($0.elements, weight: coarsened($0.weight)) })
    }

    /// The set's weighted patterns, sorted, so their order says nothing about where they came from.
    static func canonical<Element: Codable & Comparable & Hashable>(_ set: WeightedSet<Vector<Element>>) -> WeightedSet<Vector<Element>> {
        WeightedSet(set.weightedElements)
    }

    /// Drops patterns from every set until no tune's sequence can be rebuilt for certain for more than
    /// the maximum run, as far as that's possible without emptying a set.
    ///
    /// The sets are checked together, as anyone holding them could put them together.
    private func breakChains<Element: Codable & Comparable & Hashable, T: RandomNumberGenerator>(in sets: inout [Composer.SetOperation: WeightedSet<Vector<Element>>],
                                                               sequences: [[Element]],
                                                               notesBeyondElements: Int,
                                                               using generator: inout T) -> PrivacyReport.Patterns {
        let width = Int(vectorWidth)
        func longestRun() -> ReconstructionCheck.Run? {
            let patterns = Set(sets.values.flatMap { $0.weightedElements.map(\.elements) })
            return ReconstructionCheck.longestRun(in: sequences, width: width, patterns: patterns, notesBeyondElements: notesBeyondElements)
        }
        func weight(of window: [Element]) -> Int {
            sets.values.reduce(0) { $0 + $1.weight(of: Vector(window)) }
        }

        let before = longestRun()?.notes ?? 0
        var dropped = 0
        while let run = longestRun(), run.notes > maximumRun {
            let windows = ReconstructionCheck.windows(of: sequences[run.sequence], width: width)
            let middle = Double(run.windows.lowerBound + run.windows.upperBound) / 2
            // Patterns whose loss would leave every set with something in it, nearest the middle of
            // the run first, so that dropping one splits the run rather than trimming it.
            let candidates = run.windows
                .map { (position: $0, window: windows[$0]) }
                .filter { candidate in
                    sets.values.allSatisfy { !$0.contains(Vector(candidate.window)) || $0.weightedElements.count > 1 }
                }
                .shuffled(using: &generator)
                .sorted { abs(Double($0.position) - middle) < abs(Double($1.position) - middle) }
            // Of the middle half, drop the rarest.
            let central = candidates.prefix(max(1, candidates.count / 2))
            guard let chosen = central.min(by: { weight(of: $0.window) < weight(of: $1.window) }) else { break }
            for operation in Array(sets.keys) {
                sets[operation]?.remove(Vector(chosen.window))
            }
            dropped += 1
        }
        return PrivacyReport.Patterns(longestRunBefore: before, longestRunAfter: longestRun()?.notes ?? 0, dropped: dropped)
    }
}
