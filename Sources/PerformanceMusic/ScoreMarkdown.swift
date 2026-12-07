//
//  ScoreMarkdown.swift
//  PerformanceKit
//
//  Created by Michael Scott on 04/11/2026.
//

import Foundation
import PerformanceUtilities

/// A mistake in a score written in Markdown.
public struct ScoreError: Error, CustomStringConvertible, Equatable {
    /// The line of the score the mistake is on, counting from 1, or `nil` when it's in the score as a whole.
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

extension Score {
    /// Reads a score written in Markdown, its sections named by headings:
    ///
    ///     # The Ballad of Connaught Square
    ///
    ///     ## Stanza
    ///
    ///     ### Later line
    ///
    ///     - Violin, Cello: 0s–5s
    ///     - Viola: 0s–5s, 5s–end+1s at 60%
    ///     - Recite: 5.5s
    ///
    ///     ### Intermission
    ///
    ///     - Violin, Viola, Cello: 0s–7s
    ///     - Rest: 7s–8s
    ///
    /// The title comes first, as a `#` heading. Each section is a heading one level below the section
    /// it comes under, from `##` for the top level down, and a list of what plays when its division
    /// begins, like a cue sheet. The app gives the sections their meaning, looking them up by name,
    /// so any names can be used, in any order, but no two sections under the same one can share a
    /// name. A line starting with `>`, such as `> Plays before the ballad.`, describes what's around
    /// it and is otherwise skipped, so it can go anywhere.
    ///
    /// A section that says once when the part starts being recited, such as `Recite: 5.5s`, is
    /// played as an interlude. One that doesn't is played as an intermission, in full, with nothing
    /// recited in it. An intermission lasts until its last instrument stops, or until the end of a
    /// rest written after that, such as `Rest: 7s–8s`; one that lists only rests, such as the rest
    /// after a title, is silent.
    ///
    /// Every other item names some instruments, then the stretches of time they play, such as
    /// `0s–5s`, each at full volume unless written with a percentage, such as `at 60%`. A time such as
    /// `5s` is counted from the start of the section, `end` is when the recitation finishes, and
    /// `end+1s` a second after that, so those are written only where something is recited. Each
    /// instrument plays one unbroken melody through its stretches, picking it up again after a gap, so
    /// an instrument is named only once in a section. Written with `continues`, such as
    /// `Viola continues: 0s–end`, the instruments carry on the melodies they played in the part
    /// before, unless an intermission came between, so that too is written only where something is
    /// recited. The part's turn ends once the recitation and every instrument have finished.
    ///
    /// Instruments select their notes in the standard way, unless a section says otherwise with an
    /// item such as `Notes: Sombre`, which names one of the selections for the tracks after it.
    /// - Parameters:
    ///   - markdown: The score.
    ///   - instruments: The instruments the score can name. By default, an instrument for each
    ///     General MIDI program, called by the program's name, such as `Violin`.
    ///   - notes: How instruments select their notes unless a section says otherwise.
    ///   - selections: Other ways of selecting notes, by the names a section can give them.
    public init(markdown: String,
                instruments: [Instrument] = Score.programInstruments,
                notes: NoteSelection,
                selections: [String: NoteSelection] = [:]) throws {
        var reader = ScoreReader(instruments: instruments, notes: notes, selections: selections)
        for (offset, line) in markdown.components(separatedBy: .newlines).enumerated() {
            try reader.read(line.trimmingCharacters(in: .whitespaces), at: offset + 1)
        }
        self = try reader.score()
    }
}

/// A section being read, with the mistakes that depend on whether it turns out to be recited.
private struct SectionDraft {
    var section: ScoreSection
    /// The section's path of names, from the top level down.
    var path: [String]
    /// The heading's level, 1 for `##`.
    var level: Int
    /// How the tracks select their notes, until a `Notes` item says otherwise.
    var notes: NoteSelection
    /// The instruments already named in the section.
    var instruments: Set<Instrument> = []
    /// The first item that only makes sense where something is recited, such as a time from the
    /// end of the recitation, as a mistake to report if nothing is.
    var needsRecitation: ScoreError?
    /// The first rest, as a mistake to report if something is recited, as a part's turn lasts until
    /// its part and instruments have finished.
    var needsIntermission: ScoreError?

    var name: String {
        Score.name(of: path)
    }
}

/// Reads a score line by line, keeping track of the sections it's in.
private struct ScoreReader {
    let instruments: [Instrument]
    let notes: NoteSelection
    let selections: [String: NoteSelection]
    private var title: String?
    private var sections: [ScoreSection] = []
    /// The sections being read, from the top level down to the current one.
    private var open: [SectionDraft] = []
    private var lineNumber = 0

    init(instruments: [Instrument], notes: NoteSelection, selections: [String: NoteSelection]) {
        self.instruments = instruments
        self.notes = notes
        self.selections = selections
    }

    mutating func read(_ line: String, at lineNumber: Int) throws {
        self.lineNumber = lineNumber
        if line.isEmpty || line.hasPrefix(">") {
            // A blank line, or a description written as a quote, which the reader skips.
            return
        } else if let (level, heading) = Self.heading(line) {
            if level == 0 {
                guard title == nil else { throw error("The score has only one title") }
                title = heading
            } else {
                try begin(heading, level: level)
            }
        } else if let item = line.dropping(prefix: "- ") {
            guard !open.isEmpty else { throw error("A list must follow a section's heading, such as \"## Introduction\"") }
            try cue(item)
        } else {
            throw error("Expected a heading or a list item, not \"\(line)\"")
        }
    }

    mutating func score() throws -> Score {
        guard let title else { throw ScoreError(line: nil, message: "The score has no title") }
        try close(toLevel: 1)
        return Score(title: title, sections: sections)
    }

    /// The heading's level, 0 for the title's `#` and 1 for `##`, and its text, or `nil` if the line isn't a heading.
    private static func heading(_ line: String) -> (Int, String)? {
        let hashes = line.prefix { $0 == "#" }.count
        guard hashes > 0, let text = line.dropFirst(hashes).dropping(prefix: " "), !text.isEmpty else { return nil }
        return (hashes - 1, text)
    }

    /// Begins a section at the level, under the section one level above it.
    private mutating func begin(_ name: String, level: Int) throws {
        guard title != nil else { throw error("The score must begin with its title") }
        guard level <= open.count + 1 else {
            throw error("\"\(name)\" must come under a section one level above it, with \(String(repeating: "#", count: level)) headings")
        }
        try close(toLevel: level)
        let siblings = open.last?.section.sections ?? sections
        let path = open.map(\.section.name) + [name]
        guard !siblings.contains(where: { $0.name == name }) else {
            throw error("The score already has \"\(Score.name(of: path))\"")
        }
        open.append(SectionDraft(section: ScoreSection(name: name), path: path, level: level, notes: notes))
    }

    /// Finishes the sections at the level and below, checking each and putting it under its parent.
    private mutating func close(toLevel level: Int) throws {
        while let draft = open.last, draft.level >= level {
            open.removeLast()
            if draft.section.isRecited, let mistake = draft.needsIntermission {
                throw mistake
            }
            if !draft.section.isRecited, let mistake = draft.needsRecitation {
                throw mistake
            }
            if open.isEmpty {
                sections.append(draft.section)
            } else {
                open[open.count - 1].section.sections.append(draft.section)
            }
        }
    }

    /// Reads a cue in the current section: when the part is recited, such as `Recite: 5.5s`, a rest,
    /// such as `Rest: 7s–8s`, how the notes are selected, such as `Notes: Sombre`, or what some
    /// instruments play, such as `Viola: 0s–5s, 5s–end+1s at 60%`.
    private mutating func cue(_ item: String) throws {
        guard let colon = item.range(of: ": ") else {
            throw error("Expected \"Recite: 1s\" or instruments and when they play, such as \"Viola: 0s–5s\", not \"\(item)\"")
        }
        let label = String(item[..<colon.lowerBound])
        let times = String(item[colon.upperBound...])
        var draft = open.removeLast()
        defer { open.append(draft) }
        if label == "Recite" {
            guard !draft.section.isRecited else { throw error("\"\(draft.name)\" already says when to recite") }
            guard case .seconds(let seconds) = try moment(times) else {
                throw error("The recitation starts at a time from the start of the section, such as \"Recite: 1s\"")
            }
            draft.section.recitationStart = seconds
        } else if label == "Rest" {
            for text in times.components(separatedBy: ", ") {
                let rest = try stretch(text)
                guard rest.volume == 1 else { throw error("A rest has no volume") }
                guard case .seconds(let end) = rest.end else {
                    throw error("A rest is timed from the start of the section, not \"\(rest.end)\"")
                }
                draft.section.rest = max(draft.section.rest ?? 0, end)
            }
            draft.needsIntermission = draft.needsIntermission ?? error("A rest is written only in an intermission; \"\(draft.name)\" lasts until its part and instruments have finished")
        } else if label == "Notes" {
            guard let selection = selections[times] else {
                let names = selections.keys.sorted().map { "\"\($0)\"" }.joined(separator: ", ")
                throw error("No way of selecting notes named \"\(times)\"" + (names.isEmpty ? "" : "; the score knows \(names)"))
            }
            draft.notes = selection
        } else {
            var label = label
            var continues = false
            if let names = label.dropping(suffix: " continues") {
                label = names
                continues = true
                draft.needsRecitation = draft.needsRecitation ?? error("An intermission always starts its melodies afresh, so nothing in \"\(draft.name)\" continues")
            }
            let named = try label.components(separatedBy: ", ").map(instrument)
            for instrument in named {
                guard draft.instruments.insert(instrument).inserted else {
                    throw error("\(instrument) already plays in \"\(draft.name)\"; give it all its times on one line")
                }
            }
            var stretches: [Stretch] = []
            for text in times.components(separatedBy: ", ") {
                let stretch = try stretch(text)
                if let previous = stretches.last, previous.end != stretch.start, !previous.end.isBefore(stretch.start) {
                    throw error("\"\(text)\" must start after the time before it ends, \(previous.end)")
                }
                if case .afterRecitation = stretch.end {
                    draft.needsRecitation = draft.needsRecitation ?? error("Nothing is recited in \"\(draft.name)\", an intermission, so its times are from its start, not \"\(stretch.end)\"")
                }
                stretches.append(stretch)
            }
            draft.section.tracks.append(Track(instruments: named, notes: draft.notes, stretches: stretches, continues: continues))
        }
    }

    /// Reads a stretch such as `0s–5s` or `5s–end+1s at 60%`.
    private func stretch(_ text: String) throws -> Stretch {
        var range = text
        var volume = 1.0
        if let at = text.range(of: " at ", options: .backwards) {
            range = String(text[..<at.lowerBound])
            volume = try self.volume(String(text[at.upperBound...]))
        }
        let ends = range.components(separatedBy: CharacterSet(charactersIn: "–-"))
        guard ends.count == 2 else {
            throw error("\"\(range)\" isn't a stretch of time, such as \"0s–5s\"")
        }
        let start = try moment(ends[0])
        let end = try moment(ends[1])
        guard start.isBefore(end) else {
            throw error("\"\(range)\" must end after it starts")
        }
        return Stretch(start: start, end: end, volume: volume)
    }

    /// Reads a time such as `5.5s`, counted from the start of the section, or `end` or `end+1s`,
    /// counted from the end of the recitation.
    private func moment(_ text: String) throws -> Moment {
        if text == "end" {
            return .endOfRecitation
        } else if let after = text.dropping(prefix: "end+") {
            return .afterRecitation(seconds: try seconds(after))
        } else {
            return .seconds(try seconds(text))
        }
    }

    /// Reads a number of seconds such as `7s` or `0.5s`.
    private func seconds(_ text: String) throws -> Double {
        guard let number = text.dropping(suffix: "s"), let seconds = Double(number), seconds.isFinite, seconds >= 0 else {
            throw error("\"\(text)\" isn't a time in seconds, such as \"5s\", \"end\" or \"end+1s\"")
        }
        return seconds
    }

    /// Reads a volume such as `60%`.
    private func volume(_ text: String) throws -> Double {
        guard let number = text.dropping(suffix: "%"), let percent = Double(number), (0...100).contains(percent) else {
            throw error("A volume must be a percentage from 0% to 100%, not \"\(text)\"")
        }
        return percent / 100
    }

    /// Reads an instrument such as `Viola`.
    private func instrument(_ name: String) throws -> Instrument {
        guard let instrument = instruments.first(where: { $0.name == name }) else {
            throw error("No instrument named \"\(name)\"")
        }
        return instrument
    }

    private func error(_ message: String) -> ScoreError {
        ScoreError(line: lineNumber, message: message)
    }
}

private extension StringProtocol {
    /// The rest of the string after the prefix, or `nil` if it doesn't start with it.
    func dropping(prefix: String) -> String? {
        hasPrefix(prefix) ? String(dropFirst(prefix.count)) : nil
    }

    /// The string before the suffix, or `nil` if it doesn't end with it.
    func dropping(suffix: String) -> String? {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : nil
    }
}
