//
//  VoiceNotation.swift
//  PerformanceKit
//
//  Created by Michael Scott on 01/11/2026.
//

/// The roles that recite a work, taking turns one part each, starting with the first. The
/// roles are numbered from zero.
public struct VoiceNotation: Sendable, Equatable {
    public var roles: [String]


    public init(roles: [String]) {
        self.roles = roles
    }
}

/// Keeps track of the roles' turns, part by part.
public struct VoiceTurns {
    public let notation: VoiceNotation
    /// The number of parts that have taken a turn.
    private var turns = 0

    public init(notation: VoiceNotation) {
        self.notation = notation
    }

    /// The role that recites the next part, after the last role going back to the first, or zero
    /// when there are no roles.
    public mutating func nextRole() -> Int {
        defer { turns += 1 }
        let count = notation.roles.count
        return count > 0 ? turns % count : 0
    }
}
