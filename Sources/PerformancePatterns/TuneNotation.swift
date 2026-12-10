//
//  TuneNotation.swift
//  PerformanceKit
//
//  Created by Michael Scott on 10/12/2026.
//

import Foundation
import PerformanceMusic
import PerformanceUtilities

/// A mistake in a tune written in notation.
public struct TuneNotationError: Error, CustomStringConvertible, Equatable {
    /// The line the mistake is on, counting from 1, or `nil` when it's in the tune as a whole.
    public let line: Int?
    public let message: String

    public init(line: Int?, message: String) {
        self.line = line
        self.message = message
    }

    public var description: String {
        line.map { "Line \($0): \(message)" } ?? message
    }
}

extension Tune {
    /// Reads a tune written as its notes, each a pitch and a duration:
    ///
    ///     // The first phrase.
    ///     D3 quaver, C3 quaver, B2 crotchet,
    ///     F#2 dotted crotchet, Bb2 quaver
    ///
    /// Notes are separated by commas or new lines. A pitch is a letter from A to G, an optional `#`
    /// or `b`, and an octave, which may be negative, named as the kit names them, with middle C as C3.
    /// A duration is one of the ``NoteDuration`` names, such as `quaver` or `dotted minim`, in any
    /// case. Anything after `//` on a line is a comment.
    /// - Parameters:
    ///   - notation: The tune.
    ///   - title: The tune's title, which is only used in messages and never leaves the tool.
    /// - Throws: A ``TuneNotationError`` if a note is written wrongly, or there are no notes.
    public init(notation: String, title: String = "Untitled") throws {
        var notes: [Note] = []
        for (offset, line) in notation.components(separatedBy: .newlines).enumerated() {
            let code = line.components(separatedBy: "//")[0]
            for item in code.components(separatedBy: ",") {
                let item = item.trimmingCharacters(in: .whitespaces)
                guard !item.isEmpty else { continue }
                notes.append(try Self.note(item, line: offset + 1))
            }
        }
        guard !notes.isEmpty else {
            throw TuneNotationError(line: nil, message: "\(title) has no notes")
        }
        self.init(title, Cycle(elements: notes))
    }

    /// The note written as a pitch and a duration, such as `F#2 dotted crotchet`.
    static func note(_ item: String, line: Int) throws -> Note {
        let words = item.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count >= 2 else {
            throw TuneNotationError(line: line, message: "\"\(item)\" needs a pitch and a duration, such as \"D3 crotchet\"")
        }
        return Note(value: try pitch(words[0], line: line), duration: try duration(words.dropFirst().joined(separator: " "), line: line))
    }

    /// The pitch written as a letter, an optional accidental and an octave, such as `F#2` or `Bb-1`.
    static func pitch(_ word: String, line: Int) throws -> NoteValue {
        let semitones: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        var rest = Substring(word)
        guard let letter = rest.first.map({ Character($0.uppercased()) }), let semitone = semitones[letter] else {
            throw TuneNotationError(line: line, message: "\"\(word)\" isn't a pitch, such as \"F#2\"")
        }
        rest = rest.dropFirst()
        var accidental = 0
        if rest.first == "#" {
            accidental = 1
            rest = rest.dropFirst()
        } else if rest.first == "b" {
            accidental = -1
            rest = rest.dropFirst()
        }
        guard let octave = Int(rest) else {
            throw TuneNotationError(line: line, message: "\"\(word)\" has no octave, such as the 2 in \"F#2\"")
        }
        // Middle C, MIDI 60, is C3, so C-2 is MIDI 0.
        let midi = (octave + 2) * 12 + semitone + accidental
        guard let value = UInt8(exactly: midi).flatMap(NoteValue.init(rawValue:)) else {
            throw TuneNotationError(line: line, message: "\"\(word)\" is outside C-2 to G8")
        }
        return value
    }

    /// The duration written as its name, such as `dotted crotchet`, in any case and spacing.
    static func duration(_ words: String, line: Int) throws -> NoteDuration {
        let key = words.lowercased().filter { !$0.isWhitespace }
        guard let duration = NoteDuration.allCases.first(where: { $0.description.lowercased().filter { !$0.isWhitespace } == key }) else {
            let names = NoteDuration.allCases.map { $0.description.lowercased() }.joined(separator: ", ")
            throw TuneNotationError(line: line, message: "\"\(words)\" isn't a duration: use one of \(names)")
        }
        return duration
    }
}
