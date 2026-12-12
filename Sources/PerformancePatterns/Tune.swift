//
//  Tune.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

import PerformanceMusic
import PerformanceUtilities

/// A tune, whose notes are written at their pitches and durations, at the standard tempo.
///
/// Tunes never reach the kit: a ``PatternExtractor`` turns them into the ``NotePatterns`` the
/// music is composed from.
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
	/// The notes and rests, in the order they're played.
	public var notes: Cycle<Note>
	/// The tune's key, if it's been written down. Otherwise it's worked out from the notes, as ``inferredKey``.
	public var key: Key?

    /// A tune with the title, notes and rests, and the key if it's known.
    public init(_ title: String, _ notes: Cycle<Note>, key: Key? = nil) {
		self.title = title
		self.notes = notes
		self.key = key
    }

    /// The notes that sound, leaving out the rests, in the order they're played. A tune of nothing
    /// but rests is treated as its rests, so that there's always a note.
    public var soundingNotes: Cycle<Note> {
        let sounding = notes.elements.filter { !$0.isRest }
        return sounding.isEmpty ? notes : Cycle(elements: sounding)
    }

    /// The tune's key: as written, or otherwise as worked out from its notes.
    public var resolvedKey: Key {
        key ?? inferredKey
    }

    /// The key worked out from the notes, as ``Key/inferred(from:)`` does.
    public var inferredKey: Key {
        Key.inferred(from: soundingNotes.elements)
    }
    
    /// The total duration of the tune in microseconds.
    /// - Returns: The duration.
	public var totalDuration: Duration {
		return .microseconds(notes.reduce(0) { $0 + $1.duration.rawValue })
    }
    
    /// The highest note that sounds in the tune.
    /// - Returns: The note.
	public var highestNote: Note {
        soundingNotes.max()
    }
    
    /// The lowest note that sounds in the tune.
    /// - Returns: The note.
	public var lowestNote: Note {
        soundingNotes.min()
    }

    /// The most frequently used note in the tune.
    ///
    /// Notes are counted by pitch alone, ignoring their durations and velocities, and rests aren't
    /// counted. The first note in the tune with the most frequent pitch is returned.
    /// - Returns: The note.
	public var mostFrequentNote: Note {
        let sounding = soundingNotes
        let value = Cycle<NoteValue>(elements: sounding.elements.map(\.value)).mostFrequent
        guard let note = sounding.elements.first(where: { $0.value == value }) else {
            fatalError("Failed to find the most frequent note")
        }
        return note
    }
    
	/// The intervals between the notes that sound in the tune. An interval across a rest is measured
	/// from the note before it to the note after it.
	/// - Parameter width: The width of the vectors.
	/// - Returns: A weighted set of interval vectors.
   public func noteIntervalVectors(width: UInt = 2) -> NoteIntervalVectors {
		var vectors: [NoteIntervalVector] = []
		let notesSlices = soundingNotes.slices(width: width + 1)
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

	/// The durations of the notes that sound in the tune. Rests are left out.
	/// - Parameter width: The width of the vectors.
	/// - Returns: A weighted set of duration vectors.
	public func noteDurationVectors(width: UInt = 2) -> NoteDurationVectors {
		var vectors: [NoteDurationVector] = []
		let slices = soundingNotes.slices(width: width)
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
