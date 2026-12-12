//
//  Composer.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

import Foundation
import PerformanceUtilities

/// A composer composes melodies from note patterns.
public struct Composer {
    /// The ways the tunes' patterns can be combined.
    public enum SetOperation: String, CaseIterable, Sendable, Codable, CodingKeyRepresentable {
        case union
        case intersection
        case symmetricDifference
    }

    /// The patterns the melodies are composed from.
    public let patterns: NotePatterns
    /// How fast the melodies are played, in crotchets a minute, which decides how many notes fill a duration.
    public let tempo: Double
    /// The patterns of durations, one non-empty set for each set operation used, in the order of `SetOperation.allCases`.
    public let durations: [NoteDurationVectors]
    /// The patterns of intervals, one non-empty set for each set operation used, in the order of `SetOperation.allCases`.
    public let intervals: [NoteIntervalVectors]

    /// The number of intervals or durations in each pattern.
    public var vectorWidth: UInt {
        patterns.vectorWidth
    }

    /// Creates a composer that selects notes as the score notates.
    public init(selection: NoteSelection) {
        self.init(patterns: selection.patterns, operations: selection.operations, tempo: selection.tempo)
    }

    /// Creates a composer that composes from the sets the operations made.
    public init(patterns: NotePatterns, operations: [SetOperation] = SetOperation.allCases, tempo: Double = NoteDuration.standardTempo) {
        self.patterns = patterns
        self.tempo = tempo
        let used = SetOperation.allCases.filter(operations.contains)
        durations = used.compactMap { patterns.durations[$0] }.filter { !$0.isEmpty }
        intervals = used.compactMap { patterns.intervals[$0] }.filter { !$0.isEmpty }
        // A score can ask for a combination with nothing in it, so say so now rather than when a note is first composed.
        precondition(!durations.isEmpty && !intervals.isEmpty, "No note patterns \(patterns.vectorWidth) wide using \(operations)")
        // The durations of these notes are never played: an assignment opens with a duration from the patterns.
        initialNotes = Cycle(elements: patterns.pitches.map { Note(value: $0, duration: .crotchet) })
        floorNote = Note(value: patterns.lowestPitch, duration: .crotchet)
        ceilingNote = Note(value: patterns.highestPitch, duration: .crotchet)
    }
    
    // TODO: An alternative approach might be to cycle through the durations and intervals and their vectors rather than randomly choosing them.
    // nextDurationVector
    // nextIntervalVector

    /// Selects a random note duration vector.
    ///
    /// A set is chosen uniformly, then a vector is chosen from it in proportion to its weight, so vectors that occur more often in the tunes are more likely.
    /// - Parameter generator: The random number generator to use.
    public func randomDurationVector<T: RandomNumberGenerator>(using generator: inout T) -> NoteDurationVector {
        guard let randomDurations = durations.randomElement(using: &generator), let durationVector = randomDurations.weightedRandomElement(using: &generator) else {
            fatalError("Failed to get random duration vector")
        }
        return durationVector
    }

    /// Selects a random note interval vector.
    ///
    /// A set is chosen uniformly, then a vector is chosen from it in proportion to its weight, so vectors that occur more often in the tunes are more likely.
    /// - Parameter generator: The random number generator to use.
    public func randomIntervalVector<T: RandomNumberGenerator>(using generator: inout T) -> NoteIntervalVector {
        guard let randomIntervals = intervals.randomElement(using: &generator), let intervalVector = randomIntervals.weightedRandomElement(using: &generator) else {
            fatalError("Failed to get random interval vector")
        }
        return intervalVector
    }

	/// The notes the assignments start from, one for each of the patterns' pitches, from the most to the least frequent.
	public let initialNotes: Cycle<Note>

	/// Each instrument's own copy of the initial notes, started at a random position the first time the instrument is composed for.
	///
	/// Each of an instrument's assignments opens on the next note of its copy, so successive melodies start on different pitches
	/// and the instruments don't move through the pitches in step.
	private(set) var instrumentInitialNotes: [String: Cycle<Note>] = [:]

	/// The highest of the patterns' pitches.
	public let ceilingNote: Note

	/// The lowest of the patterns' pitches, so that the range spans every tune as the ceiling does.
	public let floorNote: Note

    /// Composes an assignment for the specified instrument and duration.
    ///
    /// The assignment opens on the pitch of the next initial note, then moves by intervals drawn from the tunes.
    /// An instrument with a range plays the tunes' pitches moved by whole octaves into it, and is kept
    /// within its range; one without stays at the tunes' pitches, within their extremes.
    /// - Parameters:
    ///   - instrument: An instrument.
    ///   - duration: A duration. Note that this should be sufficiently long to ensure that some notes are assigned.
    ///   - generator: The random number generator the patterns and dynamics are chosen with.
    /// - Returns: The assignment.
    public mutating func composeAssignment<T: RandomNumberGenerator>(instrument: Instrument, duration: Duration, using generator: inout T) -> Assignment {
        if let style = patterns.style {
            return composeAssignment(in: style, instrument: instrument, duration: duration, using: &generator)
        }
        let (floor, ceiling) = bounds(for: instrument)
        let shift = octaveShift(for: instrument)
        let initialNote = nextInitialNote(for: instrument, using: &generator)
        let openingDuration = randomDurationVector(using: &generator).first ?? initialNote.duration
        let openingValue = Self.clamp(Int(initialNote.value.rawValue) + shift, floor: floor, ceiling: ceiling)
        let opening = Note(value: openingValue, on: NoteVelocity.gaussianRandom(using: &generator), duration: openingDuration)
        var previousNote = opening
        var notes: [Note] = [opening]
        var currentDuration: Duration = openingDuration.duration(atTempo: tempo)
        while currentDuration < duration {
            for (interval, noteDuration) in zip(randomIntervalVector(using: &generator), randomDurationVector(using: &generator)) {
                let note = previousNote.nextNote(interval: interval, duration: noteDuration, ceiling: ceiling, floor: floor, using: &generator)
                notes.append(note)
                previousNote = note
                currentDuration += noteDuration.duration(atTempo: tempo)
            }
        }
        precondition(notes.count > 0, "No notes assigned to \(instrument)")
        return Assignment(instrument: instrument, notes: Cycle<Note>(elements: notes))
    }

    /// The lowest and highest notes the instrument's melodies may reach: its range, or without one,
    /// the tunes' extremes.
    public func bounds(for instrument: Instrument) -> (floor: Note, ceiling: Note) {
        guard let range = instrument.range else { return (floorNote, ceilingNote) }
        return (Note(value: range.lowerBound, duration: floorNote.duration), Note(value: range.upperBound, duration: ceilingNote.duration))
    }

    /// The whole octaves, in semitones, that move the tunes into the instrument's range: up until
    /// their lowest note is in range, then down for as long as their highest note is above it and the
    /// lowest would stay in range. Zero for an instrument without a range.
    public func octaveShift(for instrument: Instrument) -> Int {
        guard let range = instrument.range else { return 0 }
        let lowest = Int(floorNote.value.rawValue)
        let highest = Int(ceilingNote.value.rawValue)
        let lower = Int(range.lowerBound.rawValue)
        let upper = Int(range.upperBound.rawValue)
        var shift = 0
        while lowest + shift < lower {
            shift += 12
        }
        while highest + shift > upper, lowest + shift - 12 >= lower {
            shift -= 12
        }
        return shift
    }

    /// The note value nearest the MIDI note number, kept between the floor and the ceiling.
    private static func clamp(_ value: Int, floor: Note, ceiling: Note) -> NoteValue {
        let clamped = min(max(value, Int(floor.value.rawValue)), Int(ceiling.value.rawValue))
        guard let noteValue = NoteValue(rawValue: UInt8(clamped)) else {
            fatalError("Undefined note value: \(clamped)")
        }
        return noteValue
    }

    /// The note the instrument's next assignment opens on, from its own copy of the initial notes.
    private mutating func nextInitialNote<T: RandomNumberGenerator>(for instrument: Instrument, using generator: inout T) -> Note {
        if instrumentInitialNotes[instrument.name] == nil {
            let start = Int.random(in: initialNotes.elements.indices, using: &generator)
            instrumentInitialNotes[instrument.name] = Cycle(elements: initialNotes.elements, startingAt: start)
        }
        return instrumentInitialNotes[instrument.name, default: initialNotes].next()
    }

    // MARK: - Composing in a style

    /// The group of the style the composer composes in, and its home note, as a pitch class.
    public struct Tonality: Sendable, Hashable {
        /// The index of the group among the style's groups.
        public let group: Int
        /// The home note, from C, 0, to B, 11.
        public let tonic: Int
    }

    /// The group and home note every assignment is composed in, chosen with the first assignment, so
    /// that every instrument the composer composes for plays in the same key. `nil` until then, and
    /// always without a style.
    public private(set) var tonality: Tonality?

    /// The tonality, choosing it the first time: a group in proportion to its tunes, then one of its
    /// tunes' home notes in proportion to how many tunes have it.
    private mutating func tonality<T: RandomNumberGenerator>(in style: MelodicStyle, using generator: inout T) -> Tonality {
        if let tonality { return tonality }
        let group = Self.randomIndex(weights: style.groups.map { Double($0.tuneCount) }, using: &generator)
        let tonic = Self.randomIndex(weights: style.groups[group].homeNotes.map(Double.init), using: &generator)
        let chosen = Tonality(group: group, tonic: tonic)
        tonality = chosen
        return chosen
    }

    /// One move of a motif: the semitones moved to a note, and how long that note lasts.
    private struct Step {
        let semitones: Int
        let duration: NoteDuration
    }

    /// The chance a repeated motif's note is chosen afresh, so that repeats vary a little.
    static let variation = 0.25

    /// Composes an assignment in the style.
    ///
    /// The melody moves by the intervals and durations of the patterns, but each pitch is chosen from
    /// those near where the interval leads, weighing how well each fits the style: how much its scale
    /// degree is used, how often it follows the last, whether it turns back after a jump as the tunes
    /// do, and how near it is to where the tunes spend their time. Now and then a motif the melody has
    /// already played comes back, slightly varied. After about as many notes as the tunes play between
    /// pauses, the melody moves to a note the tunes pause on and pauses there.
    private mutating func composeAssignment<T: RandomNumberGenerator>(in style: MelodicStyle, instrument: Instrument, duration: Duration, using generator: inout T) -> Assignment {
        let tonality = tonality(in: style, using: &generator)
        let group = style.groups[tonality.group]
        let (floor, ceiling) = bounds(for: instrument)
        let lowest = Int(floor.value.rawValue)
        let highest = Int(ceiling.value.rawValue)
        let shift = octaveShift(for: instrument)

        // Where the tunes spend their time, moved into the instrument's range as the tunes are.
        let low = min(max(Int(floorNote.value.rawValue) + shift, lowest), highest)
        let high = min(max(Int(ceilingNote.value.rawValue) + shift, lowest), highest)
        let centre = Double(low) + Double(group.register.centre) / 100 * Double(high - low)
        let spread = max(Double(group.register.spread) / 100 * Double(high - low), 1.5)

        func degree(_ value: Int) -> Int {
            MelodicStyle.Group.degree(of: value, tonic: tonality.tonic)
        }

        /// How well the pitch fits the style, moving from the previous pitch after the last move.
        func fit(_ pitch: Int, from previous: Int, after lastMove: Int?, pausing: Bool) -> Double {
            var weight = MelodicStyle.Group.likelihood(group.degrees[degree(pitch)])
            let row = group.transitions[degree(previous)]
            if row.contains(where: { $0 > 0 }) {
                weight *= MelodicStyle.Group.likelihood(row[degree(pitch)])
            }
            if let lastMove, lastMove != 0 {
                let move = pitch - previous
                let reversal = group.reversal(after: lastMove)
                weight *= move == 0 ? 0.5 : (move > 0) != (lastMove > 0) ? reversal : 1 - reversal
            }
            let distance = (Double(pitch) - centre) / spread
            weight *= exp(-0.5 * distance * distance) + 0.05
            if pausing, let pauses = group.pauses {
                weight *= MelodicStyle.Group.likelihood(pauses.degrees[degree(pitch)])
            }
            return weight
        }

        /// A pitch near where the move from the previous pitch leads, chosen by how well each fits.
        func choosePitch(from previous: Int, moving semitones: Int, after lastMove: Int?, pausing: Bool) -> Int {
            let target = min(max(previous + semitones, lowest), highest)
            let nearness = [1.0, 0.35, 0.1]
            let candidates = (max(target - 2, lowest)...min(target + 2, highest)).map { $0 }
            let weights = candidates.map { nearness[abs($0 - target)] * fit($0, from: previous, after: lastMove, pausing: pausing) }
            return candidates[Self.randomIndex(weights: weights, using: &generator)]
        }

        func noteValue(_ pitch: Int) -> NoteValue {
            guard let value = NoteValue(rawValue: UInt8(pitch)) else {
                fatalError("Undefined note value: \(pitch)")
            }
            return value
        }

        // The opening: the next initial note, moved into range, then to the best fitting pitch near it.
        let initialNote = nextInitialNote(for: instrument, using: &generator)
        let openingDuration = randomDurationVector(using: &generator).first ?? initialNote.duration
        let start = min(max(Int(initialNote.value.rawValue) + shift, lowest), highest)
        let openingPitch = (max(start - 2, lowest)...min(start + 2, highest)).max { lhs, rhs in
            let lhsWeight = MelodicStyle.Group.likelihood(group.degrees[degree(lhs)]) / Double(1 + abs(lhs - start))
            let rhsWeight = MelodicStyle.Group.likelihood(group.degrees[degree(rhs)]) / Double(1 + abs(rhs - start))
            return lhsWeight < rhsWeight
        } ?? start
        var notes = [Note(value: noteValue(openingPitch), on: NoteVelocity.gaussianRandom(using: &generator), duration: openingDuration)]
        var currentDuration = openingDuration.duration(atTempo: tempo)

        var previous = openingPitch
        var lastMove: Int?
        var motifs: [[Step]] = []
        var sincePause = 1
        var pauseSpacing = nextPauseSpacing(group, using: &generator)

        while currentDuration < duration {
            // A motif played before, or a fresh one from the patterns.
            let repeating = !motifs.isEmpty && Double.random(in: 0..<100, using: &generator) < Double(group.repetition)
            let steps: [Step]
            if repeating, let motif = motifs.randomElement(using: &generator) {
                steps = motif
            } else {
                steps = zip(randomIntervalVector(using: &generator), randomDurationVector(using: &generator)).map { interval, duration in
                    Step(semitones: interval.semitones, duration: duration)
                }
            }

            var played: [Step] = []
            for step in steps {
                let pausing = pauseSpacing.map { sincePause + 1 >= $0 } ?? false
                let exact = previous + step.semitones
                let keep = repeating && !pausing && (lowest...highest).contains(exact) && Double.random(in: 0..<1, using: &generator) >= Self.variation
                let pitch = keep ? exact : choosePitch(from: previous, moving: step.semitones, after: lastMove, pausing: pausing)
                var noteDuration = step.duration
                if pausing, group.pauses?.kind == .longNotes, let length = Self.randomShare(group.pauses?.lengths, using: &generator) {
                    noteDuration = max(noteDuration, length)
                }
                notes.append(Note(value: noteValue(pitch), on: NoteVelocity.gaussianRandom(using: &generator), duration: noteDuration))
                currentDuration += noteDuration.duration(atTempo: tempo)
                played.append(Step(semitones: pitch - previous, duration: noteDuration))
                if pitch != previous {
                    lastMove = pitch - previous
                }
                previous = pitch
                sincePause += 1

                if pausing {
                    if group.pauses?.kind == .rests, let length = Self.randomShare(group.pauses?.lengths, using: &generator) {
                        notes.append(.rest(length, at: noteValue(pitch)))
                        currentDuration += length.duration(atTempo: tempo)
                    }
                    sincePause = 0
                    pauseSpacing = nextPauseSpacing(group, using: &generator)
                }
            }
            if !repeating {
                motifs.append(played)
            }
        }
        return Assignment(instrument: instrument, notes: Cycle<Note>(elements: notes))
    }

    /// How many notes to play before the next pause, or `nil` if the style never pauses.
    private func nextPauseSpacing<T: RandomNumberGenerator>(_ group: MelodicStyle.Group, using generator: inout T) -> Int? {
        Self.randomShare(group.pauses?.spacing, using: &generator)
    }

    /// A value chosen in proportion to its weight, or `nil` if there are none.
    private static func randomShare<Value, T: RandomNumberGenerator>(_ shares: [MelodicStyle.Share<Value>]?, using generator: inout T) -> Value? {
        guard let shares, !shares.isEmpty else { return nil }
        return shares[randomIndex(weights: shares.map { Double($0.weight) }, using: &generator)].value
    }

    /// An index chosen in proportion to the weights, or uniformly if they're all 0.
    static func randomIndex<T: RandomNumberGenerator>(weights: [Double], using generator: inout T) -> Int {
        precondition(!weights.isEmpty, "Nothing to choose from")
        let total = weights.reduce(0) { $0 + max($1, 0) }
        guard total > 0 else { return Int.random(in: weights.indices, using: &generator) }
        var remaining = Double.random(in: 0..<total, using: &generator)
        for (index, weight) in weights.enumerated() {
            remaining -= max(weight, 0)
            if remaining < 0 { return index }
        }
        return weights.count - 1
    }

    /// Composes an assignment for the specified instrument and duration, chosen with the system's random number generator.
    public mutating func composeAssignment(instrument: Instrument, duration: Duration) -> Assignment {
        var generator = SystemRandomNumberGenerator()
        return composeAssignment(instrument: instrument, duration: duration, using: &generator)
    }
}
