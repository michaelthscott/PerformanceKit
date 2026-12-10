//
//  Composer.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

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

    /// Composes an assignment for the specified instrument and duration, chosen with the system's random number generator.
    public mutating func composeAssignment(instrument: Instrument, duration: Duration) -> Assignment {
        var generator = SystemRandomNumberGenerator()
        return composeAssignment(instrument: instrument, duration: duration, using: &generator)
    }
}
