//
//  Note.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

import PerformanceUtilities

/// A music note: a pitch, how loudly it starts, and how long it lasts.
///
/// Notes are ordered by pitch alone, so the lowest and highest notes of a tune can be found whatever
/// their durations.
public struct Note: Sendable {
    /// A note of any pitch and duration, at the default velocity.
    public static func randomNote() -> Note {
        Note(value: NoteValue.randomValue, duration: NoteDuration.randomDuration)
    }

    /// The pitch.
    public let value: NoteValue
    /// The velocity the note starts with. There's no release velocity, as the sampler doesn't take one when a note stops.
    public let on: NoteVelocity
    /// How long the note lasts, at the standard tempo.
    public let duration: NoteDuration

    /// A note of the pitch, starting at the velocity and lasting the duration.
    public init(value: NoteValue, on: NoteVelocity = .mp, duration: NoteDuration) {
        self.value = value
        self.on = on
        self.duration = duration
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
        "\(value) \(duration)"
    }
}
