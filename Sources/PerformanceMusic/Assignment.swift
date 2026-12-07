//
//  Assignment.swift
//  PerformanceKit
//
//  Created by Michael Scott on 24/01/2024.
//

import Foundation
import PerformanceUtilities

/// An assignment of an instrument to play a cycle of notes.
public struct Assignment: Sendable {
	public let instrument: Instrument
	public let notes: Cycle<Note>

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
