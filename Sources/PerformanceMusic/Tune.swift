//
//  Tune.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

import PerformanceUtilities

public typealias NoteDurationVector = Vector<NoteDuration>
public typealias NoteIntervalVector = Vector<NoteInterval>
public typealias NoteDurationVectors = WeightedSet<NoteDurationVector>
public typealias NoteIntervalVectors = WeightedSet<NoteIntervalVector>

/// A tune, whose notes are written at their pitches and durations, at the standard tempo.
///
/// The package has no tunes of its own: each app writes the tunes its music is composed from.
public struct Tune: Sendable, Hashable {
    /// A tune of random notes, at least one, at the default velocity.
    public static func randomTune(title: String, length: Int) -> Tune {
        let count = length > 0 ? length : 1
        var notes: [Note] = []
        for _ in 0..<count {
            notes.append(Note.randomNote())
        }
        return Tune(title, Cycle<Note>(elements: notes))
    }

	public let title: String
	/// The notes, in the order they're played.
	public var notes: Cycle<Note>

    /// A tune with the title and notes.
    public init(_ title: String, _ notes: Cycle<Note>) {
		self.title = title
		self.notes = notes
    }
    
    /// The total duration of the tune in microseconds.
    /// - Returns: The duration.
	public var totalDuration: Duration {
		return .microseconds(notes.reduce(0) { $0 + $1.duration.rawValue })
    }
    
    /// The highest note in the tune.
    /// - Returns: The note.
	public var highestNote: Note {
        notes.max()
    }
    
    /// The lowest note in the tune.
    /// - Returns: The note.
	public var lowestNote: Note {
        notes.min()
    }

    /// The most frequently used note in the tune.
    ///
    /// Notes are counted by pitch alone, ignoring their durations and velocities. The first note in the tune with the most frequent pitch is returned.
    /// - Returns: The note.
	public var mostFrequentNote: Note {
        let value = Cycle<NoteValue>(elements: notes.elements.map(\.value)).mostFrequent
        guard let note = notes.elements.first(where: { $0.value == value }) else {
            fatalError("Failed to find the most frequent note")
        }
        return note
    }
    
	/// The  intervals between the notes used in the tune.
	/// - Parameter width: The width of the vectors.
	/// - Returns: A weighted set of interval vectors.
   public func noteIntervalVectors(width: UInt = 2) -> NoteIntervalVectors {
		var vectors: [NoteIntervalVector] = []
		let notesSlices = notes.slices(width: width + 1)
		for notesSlice in notesSlices {
			var elements: [NoteInterval] = []
			let notePairsWindow = notesSlice.slices(width: 2)
			for notePair in notePairsWindow {
				let note1 = notePair[notePair.startIndex]
				let note2 = notePair[notePair.index(after: notePair.startIndex)]
				elements.append(NoteInterval(from: note1, to: note2))
			}
			vectors.append(Vector(elements, weight: 1))
		}
		return NoteIntervalVectors(vectors)
	}

	/// The note durations used in the tune.
	/// - Parameter width: The width of the vectors.
	/// - Returns: A weighted set of duration vectors.
	public func noteDurationVectors(width: UInt = 2) -> NoteDurationVectors {
		var vectors: [NoteDurationVector] = []
		let slices = notes.slices(width: width)
		for slice in slices {
			var elements: [NoteDuration] = []
			for note in slice {
				elements.append(note.duration)
			}
			vectors.append(Vector(elements, weight: 1))
		}
		return NoteDurationVectors(vectors)
	}
    
}
