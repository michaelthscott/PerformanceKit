//
//  Composer.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

import PerformanceUtilities

/// A composer composes melodies from the patterns in its tunes.
public struct Composer {
    /// The ways the tunes' patterns can be combined.
    public enum SetOperation: String, CaseIterable, Sendable {
        case union
        case intersection
        case symmetricDifference
    }
    
    // TODO: We could treat vector width as a ceiling and reduce it until all the following functions return non-empty sets.
    // When we have more than two tunes, unions are accumulative. Symmetric differences are gradually accumulative, but can also be reductive. Intersections are gradually reductive.
    // What we currently do is to discard empty sets, these are more likely to occur with wider vectors because of the increasing difference between the elements.
    
    /// The non-empty sets made by combining the tunes in each of the operations, in the order of `SetOperation.allCases`.
    public static func nonEmptyDurationSets(from tunes: [Tune], with vectorWidth: UInt, using operations: [SetOperation] = SetOperation.allCases) -> [NoteDurationVectors] {
        var array: [NoteDurationVectors] = []
        for operation in SetOperation.allCases where operations.contains(operation) {
            let set = durations(from: tunes, using: operation, with: vectorWidth)
            if !set.isEmpty {
                array.append(set)
            }
        }
        return array
    }
    
    /// The non-empty sets made by combining the tunes in each of the operations, in the order of `SetOperation.allCases`.
    public static func nonEmptyIntervalSets(from tunes: [Tune], with vectorWidth: UInt, using operations: [SetOperation] = SetOperation.allCases) -> [NoteIntervalVectors] {
        var array: [NoteIntervalVectors] = []
        for operation in SetOperation.allCases where operations.contains(operation) {
            let set = intervals(from: tunes, using: operation, with: vectorWidth)
            if !set.isEmpty {
                array.append(set)
            }
        }
        return array
    }
    
    public static func durations(from tunes: [Tune], using operation: SetOperation, with vectorWidth: UInt) -> NoteDurationVectors {
        guard let first = tunes.first else { return [] }
        return tunes.dropFirst().reduce(into: first.noteDurationVectors(width: vectorWidth)) { set, tune in
            switch operation {
            case .union:
                set.formUnion(tune.noteDurationVectors(width: vectorWidth))
            case .intersection:
                set.formIntersection(tune.noteDurationVectors(width: vectorWidth))
            case .symmetricDifference:
                set.formSymmetricDifference(tune.noteDurationVectors(width: vectorWidth))
            }
        }
    }
    
    public static func intervals(from tunes: [Tune], using operation: SetOperation, with vectorWidth: UInt) -> NoteIntervalVectors {
        guard let first = tunes.first else { return [] }
        return tunes.dropFirst().reduce(into: first.noteIntervalVectors(width: vectorWidth)) { set, tune in
            switch operation {
            case .union:
                set.formUnion(tune.noteIntervalVectors(width: vectorWidth))
            case .intersection:
                set.formIntersection(tune.noteIntervalVectors(width: vectorWidth))
            case .symmetricDifference:
                set.formSymmetricDifference(tune.noteIntervalVectors(width: vectorWidth))
            }
        }
    }

    /// The tunes the patterns are taken from.
    public let tunes: [Tune]
    /// The number of intervals or durations in each pattern.
    public let vectorWidth: UInt
    /// How fast the melodies are played, in crotchets a minute, which decides how many notes fill a duration.
    public let tempo: Double
    /// The patterns of durations, one non-empty set for each set operation.
    public let durations: [NoteDurationVectors]
    /// The patterns of intervals, one non-empty set for each set operation.
    public let intervals: [NoteIntervalVectors]

    /// Creates a composer that selects notes as the score notates.
    public init(selection: NoteSelection) {
        self.init(tunes: selection.tunes, vectorWidth: selection.vectorWidth, operations: selection.operations, tempo: selection.tempo)
    }
    
    public init(tunes: [Tune], vectorWidth: UInt, operations: [SetOperation] = SetOperation.allCases, tempo: Double = NoteDuration.standardTempo) {
        self.tunes = tunes
        self.vectorWidth = vectorWidth
        self.tempo = tempo
        durations = Self.nonEmptyDurationSets(from: tunes, with: vectorWidth, using: operations)
        intervals = Self.nonEmptyIntervalSets(from: tunes, with: vectorWidth, using: operations)
        // A score can ask for a combination with nothing in it, so say so now rather than when a note is first composed.
        precondition(!durations.isEmpty && !intervals.isEmpty, "No note patterns from \(tunes.map(\.title)) \(vectorWidth) wide using \(operations)")
        // These are fixed by the tunes, so work them out once rather than for every note composed.
        initialNotes = Self.initialNotes(from: tunes)
        guard let ceiling = tunes.map(\.highestNote).max() else {
            fatalError("Failed to find highest note")
        }
        guard let floor = tunes.map(\.lowestNote).min() else {
            fatalError("Failed to find lowest note")
        }
        ceilingNote = ceiling
        floorNote = floor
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

	/// The notes the assignments start from, one for each pitch in the tunes, from the most to the least frequent.
	public let initialNotes: Cycle<Note>

	/// Each instrument's own copy of the initial notes, started at a random position the first time the instrument is composed for.
	///
	/// Each of an instrument's assignments opens on the next note of its copy, so successive melodies start on different pitches
	/// and the instruments don't move through the pitches in step.
	private(set) var instrumentInitialNotes: [String: Cycle<Note>] = [:]

	/// One note for each pitch in the tunes, the first played at that pitch, from the most to the least frequent pitch across all the tunes.
	public static func initialNotes(from tunes: [Tune]) -> Cycle<Note> {
		let notes = tunes.flatMap(\.notes.elements)
		let values = Cycle<NoteValue>(elements: notes.map(\.value)).elementsByFrequency
		return Cycle(elements: values.compactMap { value in notes.first { $0.value == value } })
	}

	/// The highest note across all the tunes.
	public let ceilingNote: Note

	/// The lowest note across all the tunes, so that the range spans every tune as the ceiling does.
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
