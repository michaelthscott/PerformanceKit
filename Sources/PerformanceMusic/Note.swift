//
//  Note.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

import PerformanceUtilities

/// A music note: a pitch, how loudly it starts, and how long it lasts. A rest is a note that's
/// silent for its duration.
///
/// Notes are ordered by pitch alone, so the lowest and highest notes of a tune can be found whatever
/// their durations.
public struct Note: Sendable {
    /// A note of any pitch and duration, at the default velocity.
    public static func randomNote() -> Note {
        Note(value: NoteValue.randomValue, duration: NoteDuration.randomDuration)
    }

    /// A silence lasting the duration.
    ///
    /// A rest keeps a pitch, the one the melody was at, so that the interval to the note after it is
    /// measured from the note before it, and it doesn't stretch the melody's range.
    public static func rest(_ duration: NoteDuration, at value: NoteValue) -> Note {
        Note(value: value, duration: duration, isRest: true)
    }

    /// The pitch, or for a rest, the pitch the melody was at.
    public let value: NoteValue
    /// The velocity the note starts with. There's no release velocity, as the sampler doesn't take one when a note stops.
    public let on: NoteVelocity
    /// How long the note lasts, at the standard tempo.
    public let duration: NoteDuration
    /// Whether the note is a rest, which is silent for its duration.
    public let isRest: Bool

    /// A note of the pitch, starting at the velocity and lasting the duration, or a rest of the duration if `isRest` is true.
    public init(value: NoteValue, on: NoteVelocity = .mp, duration: NoteDuration, isRest: Bool = false) {
        self.value = value
        self.on = on
        self.duration = duration
        self.isRest = isRest
    }

    /// The note the interval moves to, kept between the floor and the ceiling, with a dynamic chosen with the generator.
    public func nextNote<T: RandomNumberGenerator>(interval nextInterval: NoteInterval, duration nextDuration: NoteDuration, ceiling: Note, floor: Note, using generator: inout T) -> Note {
        var nextValue = 0
        switch nextInterval {
        case .rising(let by):
            nextValue = min(Int(value.rawValue) + by, Int(ceiling.value.rawValue))
        case .falling(let by):
            nextValue = max(Int(value.rawValue) - by, Int(floor.value.rawValue))
        case .level:
            nextValue = Int(value.rawValue)
        }
        guard let nextNoteValue = NoteValue(rawValue: UInt8(nextValue)) else {
            fatalError("Undefined note value: \(nextValue)")
        }
        return Note(value: nextNoteValue, on: NoteVelocity.gaussianRandom(using: &generator), duration: nextDuration)
    }
}

extension Note: Comparable {
    public static func < (lhs: Note, rhs: Note) -> Bool {
        lhs.value < rhs.value
    }
}

extension Note: Hashable {
	
}

extension Note: CustomStringConvertible {
    public var description: String {
        isRest ? "Rest \(duration)" : "\(value) \(duration)"
    }
}
