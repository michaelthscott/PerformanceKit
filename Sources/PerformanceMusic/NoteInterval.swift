//
//  NoteInterval.swift
//  PerformanceKit
//
//  Created by Michael Scott on 07/12/2023.
//

import PerformanceUtilities

/// The move in pitch from one note to the next, in semitones.
public enum NoteInterval: Sendable {
   /// The pitch rises by the number of semitones.
   case rising(by: Int)
   /// The pitch falls by the number of semitones.
   case falling(by: Int)
   /// The pitch stays the same.
   case level

   /// The interval from the first note's pitch to the second's.
   public init(from: Note, to: Note) {
        let difference = Int(to.value.rawValue) - Int(from.value.rawValue)
        switch difference {
        case ..<0:
           self = .falling(by: abs(difference))
        case 0:
           self = .level
        default:
           self = .rising(by: difference)
        }
    }
}

extension NoteInterval {
    /// The interval in semitones: positive rising, negative falling, and 0 level.
    public var semitones: Int {
        switch self {
        case .rising(let by): by
        case .falling(let by): -by
        case .level: 0
        }
    }
}

extension NoteInterval: Equatable {
}

extension NoteInterval: Comparable {
}

extension NoteInterval: Hashable {
}

extension NoteInterval: Codable {
}
