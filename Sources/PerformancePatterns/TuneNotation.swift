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
    /// Reads a tune written as its notes, each a pitch and a duration, and its rests:
    ///
    ///     // The first phrase.
    ///     D3 quaver, C3 quaver, B2 crotchet, rest quaver,
    ///     F#2 dotted crotchet, Bb2 quaver
    ///
    /// Notes are separated by commas or new lines. A pitch is a letter from A to G, an optional `#`
    /// or `b`, and an octave, which may be negative, named as the kit names them, with middle C as C3.
    /// A duration is one of the ``NoteDuration`` names, such as `quaver` or `dotted minim`, in any
    /// case. A rest is `rest` and a duration. Anything after `//` on a line is a comment.
    ///
    /// The tune's key is worked out from its notes. If that goes wrong, a line such as `key: D` or
    /// `key: E minor` says what it is.
    /// - Parameters:
    ///   - notation: The tune.
    ///   - title: The tune's title, which is only used in messages and never leaves the tool.
    /// - Throws: A ``TuneNotationError`` if a note or the key is written wrongly, or there are no
    ///   notes that sound.
    public init(notation: String, title: String = "Untitled") throws {
        // Rests take the pitch of the note before them, which isn't known until it's read.
        var items: [(value: NoteValue?, duration: NoteDuration)] = []
        var key: Key?
        for (offset, line) in notation.components(separatedBy: .newlines).enumerated() {
            let code = line.components(separatedBy: "//")[0]
            let trimmed = code.trimmingCharacters(in: .whitespaces)
            if trimmed.lowercased().hasPrefix("key:") {
                guard key == nil else {
                    throw TuneNotationError(line: offset + 1, message: "\(title) has more than one key")
                }
                key = try Self.key(String(trimmed.dropFirst(4)), line: offset + 1)
                continue
            }
            for item in code.components(separatedBy: ",") {
                let item = item.trimmingCharacters(in: .whitespaces)
                guard !item.isEmpty else { continue }
                items.append(try Self.item(item, line: offset + 1))
            }
        }
        guard let firstPitch = items.lazy.compactMap(\.value).first else {
            throw TuneNotationError(line: nil, message: "\(title) has no notes")
        }
        var previous = firstPitch
        let notes = items.map { item -> Note in
            guard let value = item.value else {
                return .rest(item.duration, at: previous)
            }
            previous = value
            return Note(value: value, duration: item.duration)
        }
        self.init(title, Cycle(elements: notes), key: key)
    }

    /// The note written as a pitch and a duration, such as `F#2 dotted crotchet`.
    static func note(_ item: String, line: Int) throws -> Note {
        let words = item.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count >= 2 else {
            throw TuneNotationError(line: line, message: "\"\(item)\" needs a pitch and a duration, such as \"D3 crotchet\"")
        }
        return Note(value: try pitch(words[0], line: line), duration: try duration(words.dropFirst().joined(separator: " "), line: line))
    }

    /// The note or rest written, such as `F#2 dotted crotchet` or `rest quaver`, with no pitch for a rest.
    static func item(_ item: String, line: Int) throws -> (value: NoteValue?, duration: NoteDuration) {
        let words = item.split(whereSeparator: \.isWhitespace).map(String.init)
        if words.first?.lowercased() == "rest" {
            guard words.count >= 2 else {
                throw TuneNotationError(line: line, message: "\"\(item)\" needs a duration, such as \"rest crotchet\"")
            }
            return (nil, try duration(words.dropFirst().joined(separator: " "), line: line))
        }
        let note = try note(item, line: line)
        return (note.value, note.duration)
    }

    /// The key written as a home note and an optional `major` or `minor`, such as `D` or `F# minor`.
    static func key(_ words: String, line: Int) throws -> Key {
        let words = words.split(whereSeparator: \.isWhitespace).map { $0.lowercased() }
        let semitones: [Character: Int] = ["c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11]
        let example = "such as \"key: D\" or \"key: E minor\""
        guard let name = words.first, words.count <= 2, let letter = name.first, let semitone = semitones[letter] else {
            throw TuneNotationError(line: line, message: "The key needs a home note, \(example)")
        }
        let accidental: Int
        switch name.dropFirst() {
        case "": accidental = 0
        case "#": accidental = 1
        case "b": accidental = -1
        default:
            throw TuneNotationError(line: line, message: "\"\(name)\" isn't a home note, \(example)")
        }
        let mood: MelodicStyle.Mood
        switch words.dropFirst().first {
        case nil, "major": mood = .bright
        case "minor": mood = .dark
        case let other?:
            throw TuneNotationError(line: line, message: "\"\(other)\" isn't major or minor, \(example)")
        }
        return Key(tonic: semitone + accidental, mood: mood)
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
