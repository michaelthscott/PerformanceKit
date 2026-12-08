//
//  Speaker.swift
//  PerformanceKit
//
//  Created by Michael Scott on 26/11/2023.
//

import Foundation
import AVFoundation

/// A voice that can recite a role.
///
/// Speakers are identified by their voice's identifier, so the same voice in two qualities is two
/// speakers, though they share a name.
public struct Speaker {
    /// The installed voice.
    public let voice: AVSpeechSynthesisVoice

    /// A speaker in the voice.
    public init(voice: AVSpeechSynthesisVoice) {
        self.voice = voice
    }

    /// The voice's name, such as "Daniel (Enhanced)".
    public var name: String {
        voice.name
    }
}

extension Speaker: Identifiable {
    public typealias ID = String

    public var id: String {
        voice.identifier
    }
}

extension Speaker: Equatable {
    public static func == (lhs: Speaker, rhs: Speaker) -> Bool {
        lhs.id == rhs.id
    }
}

extension Speaker: Comparable {
    /// Speakers are ordered by name, and by identifier when different voices share a name, so that
    /// the ordering agrees with equality.
    public static func < (lhs: Speaker, rhs: Speaker) -> Bool {
        (lhs.name, lhs.id) < (rhs.name, rhs.id)
    }
}

extension Speaker: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension Speaker: CustomStringConvertible {
    public var description: String {
        name
    }
}
