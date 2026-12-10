//
//  NotePatterns.swift
//  PerformanceKit
//
//  Created by Michael Scott on 10/12/2026.
//

import Foundation
import PerformanceUtilities

/// The patterns melodies are composed from: everything the ``Composer`` needs from some tunes, and
/// nothing more.
///
/// The patterns hold the tunes' pitches, from the most to the least frequent, and their patterns of
/// intervals and of durations, already combined across the tunes in each ``Composer/SetOperation``.
/// They hold no titles, no order of notes, and nothing that ties a rhythm to a pitch, so the tunes
/// themselves never reach the kit. Make them privately from your tunes with the
/// `performance-patterns` tool, and ship the JSON it writes, such as in a data asset.
public struct NotePatterns: Sendable, Hashable {
    /// The version of the JSON format this kit reads and writes.
    public static let formatVersion = 1

    /// The number of intervals or durations in each pattern.
    public let vectorWidth: UInt
    /// The distinct pitches, from the most to the least frequent. Melodies open on these, and stay
    /// between the lowest and highest of them unless an instrument has a range of its own.
    public let pitches: [NoteValue]
    /// The patterns of durations made by each set operation. Operations that made nothing are left out.
    public let durations: [Composer.SetOperation: NoteDurationVectors]
    /// The patterns of intervals made by each set operation. Operations that made nothing are left out.
    public let intervals: [Composer.SetOperation: NoteIntervalVectors]

    /// Patterns of the width, with the pitches and the sets each operation made.
    ///
    /// Empty sets are left out, as though the operation had made nothing.
    /// - Precondition: There's at least one pitch, and every pattern is `vectorWidth` wide.
    public init(vectorWidth: UInt,
                pitches: [NoteValue],
                durations: [Composer.SetOperation: NoteDurationVectors],
                intervals: [Composer.SetOperation: NoteIntervalVectors]) {
        precondition(!pitches.isEmpty, "Note patterns need at least one pitch")
        precondition(durations.values.allSatisfy { $0.weightedElements.allSatisfy { $0.count == Int(vectorWidth) } }
                     && intervals.values.allSatisfy { $0.weightedElements.allSatisfy { $0.count == Int(vectorWidth) } },
                     "Every pattern must be \(vectorWidth) wide")
        self.vectorWidth = vectorWidth
        self.pitches = pitches
        self.durations = durations.filter { !$0.value.isEmpty }
        self.intervals = intervals.filter { !$0.value.isEmpty }
    }

    /// The lowest pitch.
    public var lowestPitch: NoteValue {
        guard let pitch = pitches.min() else {
            fatalError("Note patterns have no pitches")
        }
        return pitch
    }

    /// The highest pitch.
    public var highestPitch: NoteValue {
        guard let pitch = pitches.max() else {
            fatalError("Note patterns have no pitches")
        }
        return pitch
    }

    /// Reads patterns from JSON, as the `performance-patterns` tool writes it.
    /// - Throws: A `DecodingError` if the JSON isn't note patterns of a version this kit reads.
    public init(json: Data) throws {
        self = try JSONDecoder().decode(NotePatterns.self, from: json)
    }

    /// Reads patterns from a JSON file.
    public init(contentsOf url: URL) throws {
        try self.init(json: Data(contentsOf: url))
    }

    /// Reads patterns from the JSON in a data asset.
    /// - Throws: `AssetError.missing` if there's no such asset, or a `DecodingError` if it can't be read.
    public static func asset(named name: String = "NotePatterns", from bundle: Bundle = .main) throws -> NotePatterns {
        try NotePatterns(json: assetData(name, from: bundle))
    }

    /// The patterns as JSON, with sorted keys so that the same patterns always give the same file.
    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

extension NotePatterns: Codable {
    private enum CodingKeys: String, CodingKey {
        case version, vectorWidth, pitches, durations, intervals
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.formatVersion, forKey: .version)
        try container.encode(vectorWidth, forKey: .vectorWidth)
        try container.encode(pitches, forKey: .pitches)
        try container.encode(durations, forKey: .durations)
        try container.encode(intervals, forKey: .intervals)
    }

    /// Reads the patterns, checking what `init(vectorWidth:pitches:durations:intervals:)` requires,
    /// so that a damaged file is reported rather than stopping the app.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(Int.self, forKey: .version)
        guard version == Self.formatVersion else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: container,
                                                   debugDescription: "Note patterns version \(version) isn't version \(Self.formatVersion)")
        }
        let vectorWidth = try container.decode(UInt.self, forKey: .vectorWidth)
        let pitches = try container.decode([NoteValue].self, forKey: .pitches)
        guard !pitches.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .pitches, in: container, debugDescription: "Note patterns need at least one pitch")
        }
        let durations = try container.decode([Composer.SetOperation: NoteDurationVectors].self, forKey: .durations)
        let intervals = try container.decode([Composer.SetOperation: NoteIntervalVectors].self, forKey: .intervals)
        guard durations.values.allSatisfy({ $0.allSatisfy { $0.count == Int(vectorWidth) } }) else {
            throw DecodingError.dataCorruptedError(forKey: .durations, in: container, debugDescription: "Every pattern must be \(vectorWidth) wide")
        }
        guard intervals.values.allSatisfy({ $0.allSatisfy { $0.count == Int(vectorWidth) } }) else {
            throw DecodingError.dataCorruptedError(forKey: .intervals, in: container, debugDescription: "Every pattern must be \(vectorWidth) wide")
        }
        self.init(vectorWidth: vectorWidth, pitches: pitches, durations: durations, intervals: intervals)
    }
}
