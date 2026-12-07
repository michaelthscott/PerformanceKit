//
//  Score.swift
//  PerformanceKit
//
//  Created by Michael Scott on 01/11/2026.
//

import Foundation
import PerformanceUtilities

/// The score of a performance: a title, and a tree of named sections, each a cue sheet of what
/// plays when its division of the work begins.
///
/// The score doesn't know what the work's divisions are. Each app names the sections after its own
/// structure, such as `Day › Entry`, and looks them up by their path, as `score["Day", "Entry"]`,
/// playing a section with a recitation as an interlude and one without as an intermission.
public struct Score: Sendable, Equatable {
    public var title: String
    /// The top-level sections, in the order they're written.
    public var sections: [ScoreSection]

    public init(title: String, sections: [ScoreSection] = []) {
        self.title = title
        self.sections = sections
    }

    /// Reads a score written in Markdown in a data asset.
    /// - Parameters:
    ///   - name: The name of the data asset.
    ///   - bundle: The bundle holding it.
    ///   - instruments: The instruments the score can name.
    ///   - notes: How instruments select their notes unless a section says otherwise.
    ///   - selections: Other ways of selecting notes, by the names a section can give them.
    /// - Throws: `AssetError.missing` if there's no such asset, or a `ScoreError` if it's written wrongly.
    public static func asset(named name: String = "Score",
                             from bundle: Bundle = .main,
                             instruments: [Instrument] = Score.programInstruments,
                             notes: NoteSelection,
                             selections: [String: NoteSelection] = [:]) throws -> Score {
        try Score(markdown: String(decoding: assetData(name, from: bundle), as: UTF8.self),
                  instruments: instruments, notes: notes, selections: selections)
    }

    /// An instrument for each General MIDI program, called by the program's name, with no range of its own.
    public static let programInstruments = InstrumentName.allCases.map(Instrument.init(program:))

    /// The section at the path of names, from the top level down, or `nil` if there's none.
    public subscript(path: String...) -> ScoreSection? {
        self[path]
    }

    /// The section at the path of names, from the top level down, or `nil` if there's none.
    public subscript(path: [String]) -> ScoreSection? {
        guard let first = path.first, let section = sections.first(where: { $0.name == first }) else { return nil }
        return section[Array(path.dropFirst())]
    }

    /// The section at the path, played as an interlude.
    /// - Throws: A `ScoreError` if there's no such section, or it doesn't say when to recite.
    public func interlude(_ path: String...) throws -> Interlude {
        let section = try self.section(path)
        guard let interlude = section.interlude else {
            throw ScoreError(line: nil, message: "\"\(Self.name(of: path))\" doesn't say when to recite, such as \"Recite: 1s\"")
        }
        return interlude
    }

    /// The section at the path, played as an intermission.
    /// - Throws: A `ScoreError` if there's no such section, or something is recited in it.
    public func intermission(_ path: String...) throws -> Intermission {
        let section = try self.section(path)
        guard let intermission = section.intermission else {
            throw ScoreError(line: nil, message: "\"\(Self.name(of: path))\" is played as an intermission, so nothing is recited in it")
        }
        return intermission
    }

    private func section(_ path: [String]) throws -> ScoreSection {
        guard let section = self[path] else {
            throw ScoreError(line: nil, message: "The score has no \"\(Self.name(of: path))\"")
        }
        return section
    }

    /// The section's name in messages, such as `Day › Entry`.
    static func name(of path: [String]) -> String {
        path.joined(separator: " › ")
    }

    /// Every section in the score, each before the sections under it.
    public var allSections: [ScoreSection] {
        sections.flatMap(\.allSections)
    }

    /// Every distinct way the score selects notes, so that each can be prepared once.
    public var noteSelections: Set<NoteSelection> {
        Set(allSections.flatMap(\.tracks).map(\.notes))
    }

    /// Every instrument the score plays, so that each can be loaded before the performance starts.
    public var instruments: Set<Instrument> {
        Set(allSections.flatMap(\.tracks).flatMap(\.instruments))
    }
}

/// A named section of a score: what plays when its division of the work begins, and the sections under it.
///
/// A section that says when to recite is played as an interlude, and one that doesn't as an
/// intermission, in full, with nothing recited. A section that only rests, such as the rest after a
/// title appears, is an intermission with no tracks.
public struct ScoreSection: Sendable, Equatable {
    public var name: String
    public var tracks: [Track]
    /// The seconds from the start of the section to the start of the recitation, or `nil` if nothing is recited in it.
    public var recitationStart: Double?
    /// The end of the section's last rest, in seconds from its start, or `nil` if it doesn't rest.
    public var rest: Double?
    /// The sections under this one, in the order they're written.
    public var sections: [ScoreSection]

    public init(name: String, tracks: [Track] = [], recitationStart: Double? = nil, rest: Double? = nil, sections: [ScoreSection] = []) {
        self.name = name
        self.tracks = tracks
        self.recitationStart = recitationStart
        self.rest = rest
        self.sections = sections
    }

    /// Whether something is recited in the section, so it's played as an interlude.
    public var isRecited: Bool {
        recitationStart != nil
    }

    /// The section as an interlude, or `nil` if it doesn't say when to recite.
    public var interlude: Interlude? {
        recitationStart.map { Interlude(recitationStart: $0, tracks: tracks) }
    }

    /// The section as an intermission, or `nil` if something is recited in it.
    public var intermission: Intermission? {
        isRecited ? nil : Intermission(tracks: tracks, seconds: rest)
    }

    /// The section under this one at the path of names, or this one for an empty path.
    public subscript(path: [String]) -> ScoreSection? {
        guard let first = path.first else { return self }
        return sections.first { $0.name == first }?[Array(path.dropFirst())]
    }

    /// The section under this one with the name, or `nil` if there's none.
    public subscript(name: String) -> ScoreSection? {
        self[[name]]
    }

    /// This section and every section under it, each before the sections under it.
    public var allSections: [ScoreSection] {
        [self] + sections.flatMap(\.allSections)
    }
}

/// Music played in full between divisions of the work, with nothing recited.
public struct Intermission: Sendable, Equatable {
    public var tracks: [Track]
    /// The length of the intermission. It lasts at least until its last stretch ends, and can
    /// rest after that.
    public var seconds: Double

    public init(tracks: [Track] = [], seconds: Double? = nil) {
        self.tracks = tracks
        let lastEnd = tracks.flatMap(\.stretches).compactMap { stretch -> Double? in
            guard case .seconds(let seconds) = stretch.end else { return nil }
            return seconds
        }.max() ?? 0
        self.seconds = max(seconds ?? 0, lastEnd)
    }

    /// The intermission as an interlude with no recitation, for arranging its events.
    public var interlude: Interlude {
        Interlude(tracks: tracks)
    }
}

/// What happens when a part of the work begins: when the part starts being recited, and what
/// the instruments play around it. The part's turn ends once the recitation and every instrument
/// have finished.
public struct Interlude: Sendable, Equatable {
    /// The seconds from the start of the interlude to the start of the recitation.
    public var recitationStart: Double
    public var tracks: [Track]

    public init(recitationStart: Double = 0, tracks: [Track] = []) {
        self.recitationStart = recitationStart
        self.tracks = tracks
    }
}

/// Some instruments playing the same stretches of an interlude. Each instrument plays one unbroken
/// melody through all of them, so only its volume changes from one stretch to the next, and it
/// carries on where it left off after a gap.
public struct Track: Sendable, Equatable {
    public var instruments: [Instrument]
    public var notes: NoteSelection
    /// The stretches in the order they're played, none overlapping the one before.
    public var stretches: [Stretch]
    /// Whether each instrument carries on the melody it played in the part before, rather than
    /// starting a new one. An instrument that didn't play in the part before, or that an
    /// intermission came after, starts a new melody all the same.
    public var continues: Bool

    public init(instruments: [Instrument], notes: NoteSelection, stretches: [Stretch], continues: Bool = false) {
        self.instruments = instruments
        self.notes = notes
        self.stretches = stretches
        self.continues = continues
    }
}

/// A stretch of time an instrument plays for, at a volume.
public struct Stretch: Sendable, Equatable {
    public var start: Moment
    public var end: Moment
    /// The volume from 0, silent, to 1, full. The velocity of each note is scaled by it, so the
    /// notes keep their varying dynamics, only softer.
    public var volume: Double

    public init(start: Moment, end: Moment, volume: Double = 1) {
        self.start = start
        self.end = end
        self.volume = volume
    }
}

/// A moment in an interlude, counted from its start or from the end of the recitation.
public enum Moment: Sendable, Equatable {
    /// Seconds from the start of the interlude.
    case seconds(Double)
    /// Seconds after the recitation finishes.
    case afterRecitation(seconds: Double)

    /// As the recitation finishes.
    public static let endOfRecitation = Moment.afterRecitation(seconds: 0)

    /// When the moment is expected, from the start of the interlude.
    /// - Parameter recitationEnd: When the recitation is expected to finish, from the start of the interlude.
    public func expected(recitationEnd: Duration) -> Duration {
        switch self {
        case .seconds(let seconds):
            .seconds(seconds)
        case .afterRecitation(let seconds):
            recitationEnd + .seconds(seconds)
        }
    }

    /// Whether the moment is certainly before the other, whatever the length of the recitation.
    public func isBefore(_ other: Moment) -> Bool {
        switch (self, other) {
        case (.seconds(let a), .seconds(let b)), (.afterRecitation(let a), .afterRecitation(let b)):
            a < b
        case (.seconds, .afterRecitation):
            true
        case (.afterRecitation, .seconds):
            false
        }
    }
}

extension Moment: CustomStringConvertible {
    /// The moment as it's written in a score, such as `5.5s`, `end` or `end+1s`.
    public var description: String {
        switch self {
        case .seconds(let seconds):
            "\(seconds.formatted(.number.locale(Locale(identifier: "en_US_POSIX"))))s"
        case .afterRecitation(let seconds) where seconds == 0:
            "end"
        case .afterRecitation(let seconds):
            "end+\(Moment.seconds(seconds))"
        }
    }
}

extension Stretch: CustomStringConvertible {
    /// The stretch as it's written in a score, such as `5s–end+1s at 60%`.
    public var description: String {
        let range = "\(start)–\(end)"
        return volume == 1 ? range : "\(range) at \((volume * 100).formatted(.number.locale(Locale(identifier: "en_US_POSIX"))))%"
    }
}
