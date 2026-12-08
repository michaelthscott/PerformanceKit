//
//  Assignment.swift
//  PerformanceKit
//
//  Created by Michael Scott on 24/01/2024.
//

import Foundation
import PerformanceUtilities

/// An assignment of an instrument to play a cycle of notes.
///
/// A `Composer` composes an assignment for each instrument, and the `Arranger` turns it into an `Event`.
public struct Assignment: Sendable {
	/// The instrument that plays the notes.
	public let instrument: Instrument
	/// The melody, which repeats if it's played for longer than it lasts.
	public let notes: Cycle<Note>

	/// An assignment of the instrument to play the notes.
	public init(instrument: Instrument, notes: Cycle<Note>) {
		self.instrument = instrument
		self.notes = notes
	}
}

extension Assignment: CustomStringConvertible {
    public var description: String {
        "Assignment(\(instrument), \(notes))"
    }
}
