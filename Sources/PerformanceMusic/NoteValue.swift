//
//  NoteValue.swift
//  PerformanceKit
//
//  Created by Michael Scott on 07/12/2023.
//

import PerformanceUtilities

/// Note values in standard musical terminology, covering every MIDI note.
///
/// The raw value is the MIDI note number. Middle C, MIDI 60, is ``c3``, so the notes run from
/// ``cMinus2`` at 0 to ``g8`` at 127.
public enum NoteValue: UInt8, Sendable {
    // Named as the app names them, with middle C, MIDI 60, as C3, so MIDI 0 is C-2 and 127 is G8.
    case cMinus2 = 0
    case cSharpMinus2
    case dMinus2
    case dSharpMinus2
    case eMinus2
    case fMinus2
    case fSharpMinus2
    case gMinus2
    case gSharpMinus2
    case aMinus2
    case aSharpMinus2
    case bMinus2
    case cMinus1
    case cSharpMinus1
    case dMinus1
    case dSharpMinus1
    case eMinus1
    case fMinus1
    case fSharpMinus1
    case gMinus1
    case gSharpMinus1
    case aMinus1
    case aSharpMinus1
    case bMinus1
    case c0
    case cSharp0
    case d0
    case dSharp0
    case e0
    case f0
    case fSharp0
    case g0
    case gSharp0
    case a0
    case aSharp0
    case b0
    case c1
    case cSharp1
    case d1
    case dSharp1
    case e1
    case f1
    case fSharp1
    case g1
    case gSharp1
    case a1
    case aSharp1
    case b1
    case c2
    case cSharp2
    case d2
    case dSharp2
    case e2
    case f2
    case fSharp2
    case g2
    case gSharp2
    case a2
    case aSharp2
    case b2
    case c3
    case cSharp3
    case d3
    case dSharp3
    case e3
    case f3
    case fSharp3
    case g3
    case gSharp3
    case a3
    case aSharp3
    case b3
    case c4
    case cSharp4
    case d4
    case dSharp4
    case e4
    case f4
    case fSharp4
    case g4
    case gSharp4
    case a4
    case aSharp4
    case b4
    case c5
    case cSharp5
    case d5
    case dSharp5
    case e5
    case f5
    case fSharp5
    case g5
    case gSharp5
    case a5
    case aSharp5
    case b5
    case c6
    case cSharp6
    case d6
    case dSharp6
    case e6
    case f6
    case fSharp6
    case g6
    case gSharp6
    case a6
    case aSharp6
    case b6
    case c7
    case cSharp7
    case d7
    case dSharp7
    case e7
    case f7
    case fSharp7
    case g7
    case gSharp7
    case a7
    case aSharp7
    case b7
    case c8
    case cSharp8
    case d8
    case dSharp8
    case e8
    case f8
    case fSharp8
    case g8
}

/// Stored by its raw value, the MIDI note number.
extension NoteValue: Codable {}

extension NoteValue: CaseIterable {
    /// Any MIDI note, chosen with the system's random number generator.
    public static var randomValue: NoteValue {
        Self.allCases.randomElement()!
    }
}

extension NoteValue: Comparable {
    public static func < (lhs: NoteValue, rhs: NoteValue) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
