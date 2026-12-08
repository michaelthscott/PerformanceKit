//
//  Event.swift
//  PerformanceKit
//
//  Created by Michael Scott on 17/01/2024.
//

import Foundation
import PerformanceUtilities

/// An instrument playing through a cue: its melody, and the stretches of time it plays at each volume.
/// Events are `Sendable`, so they can be played off the main actor.
public struct Event: Sendable {
    /// The instrument that plays the melody.
    public let instrument: Instrument
    /// The melody, played unbroken through every stretch. It repeats if the stretches last longer than it.
    public let notes: Cycle<Note>
    /// The stretches of time the instrument plays for, and how loud, in the order they're played.
    public let stretches: [Stretch]
    /// How fast the melody is played, in crotchets a minute.
    public let tempo: Double

    public init(instrument: Instrument, notes: Cycle<Note>, stretches: [Stretch], tempo: Double = NoteDuration.standardTempo) {
        self.instrument = instrument
        self.notes = notes
        self.stretches = stretches
        self.tempo = tempo
    }
}

extension Event: CustomStringConvertible {
    public var description: String {
        "\(instrument): \(stretches.map(\.description).joined(separator: ", "))"
    }
}
