//
//  Instrument.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

import PerformanceUtilities

/// An instrument which can play notes: a player of a General MIDI program, within a range.
///
/// An instrument is told apart by its name rather than its program, so that two players of the same
/// program, such as the first and second violins of a quartet, each have a sampler and a melody of
/// their own. The sampler preset it refers to is loaded by the sound bank when its notes are played,
/// so creating an instrument has no audio side effects.
public struct Instrument: Sendable {
    /// The name the score calls the instrument by, such as `Violin I`.
    public let name: String
    /// The General MIDI program the instrument sounds with.
    public let program: InstrumentName
    /// The notes the instrument plays. Its melodies are transposed by octaves into the range and
    /// kept within it. Without a range, the melodies stay at the tunes' pitches, within the tunes' extremes.
    public let range: ClosedRange<NoteValue>?

    /// An instrument called by the name, sounding with the program, playing within the range.
    public init(name: String, program: InstrumentName, range: ClosedRange<NoteValue>? = nil) {
        self.name = name
        self.program = program
        self.range = range
    }

    /// The program's own instrument, called by the program's name, with no range of its own.
    public init(program: InstrumentName) {
        self.init(name: program.description, program: program)
    }
}

extension Instrument: Hashable {
    /// Instruments are told apart by name alone, so that a score names each just once.
    public static func == (lhs: Instrument, rhs: Instrument) -> Bool {
        lhs.name == rhs.name
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}

extension Instrument: CustomStringConvertible {
    public var description: String {
        name
    }
}
