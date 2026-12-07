//
//  Speakers.swift
//  PerformanceKit
//
//  Created by Michael Scott on 26/11/2023.
//

import Foundation
import AVFoundation
import Observation

/// How a role is recited: in which language, preferably by which voices, at what pace and volume,
/// and from where in stereo.
public struct RoleConfiguration: Sendable, Equatable {
    /// The role's name, which its volume is kept under.
    public var name: String
    /// The language the role is recited in, such as `en-GB`.
    public var language: String
    /// The voices to recite the role in, by name, the first that's installed in enhanced quality or
    /// better being chosen. Until one is, other voices in the language stand in.
    public var preferredVoiceNames: [String]
    /// What a preferred voice's rate is multiplied by, to bring it to the same pace as the other
    /// roles' voices. A voice standing in speaks at its own pace.
    public var pace: Float
    /// How loud a preferred voice is played unless the role's volume is set, from 0 to 1, so that the
    /// roles sound equally loud. A voice standing in plays at full volume.
    public var standardVolume: Float
    /// Where the role stands in stereo, from -1 on the left to 1 on the right, or `nil` to stand
    /// with the other roles spread evenly from left to right in order.
    public var pan: Float?

    public init(name: String, language: String, preferredVoiceNames: [String], pace: Float = 1, standardVolume: Float = 1, pan: Float? = nil) {
        self.name = name
        self.language = language
        self.preferredVoiceNames = preferredVoiceNames
        self.pace = pace
        self.standardVolume = standardVolume
        self.pan = pan
    }
}

/// A preferred voice that isn't installed in enhanced quality or better, and the language it speaks.
public struct MissingVoice: Sendable, Hashable {
    public let name: String
    public let language: String

    public init(name: String, language: String) {
        self.name = name
        self.language = language
    }
}

/// The voices that recite the work, one for each role.
///
/// Each role is recited by the enhanced download of one of its preferred voices. Until one is
/// installed, other voices in the role's language stand in, and the voices to download are listed,
/// so that the listener can be asked to install them.
@Observable public final class Speakers {
    /// How each role is recited, in the order of the roles.
    public let configurations: [RoleConfiguration]

    /// How loud each role is played, from 0 to 1, by the role's name, so that two roles in the same
    /// voice can be told apart. A role without a volume plays at its standard volume.
    public var volumes: [String: Float] = [:]

    /// The voice's name without its quality: "Daniel" for "Daniel (Enhanced)".
    public static func name(of voice: AVSpeechSynthesisVoice) -> String {
        VoiceSelection<AVSpeechSynthesisVoice>.baseName(of: voice.name)
    }

    /// The configuration of the role, wrapping around the roles, or `nil` without any.
    public func configuration(forRole role: Int) -> RoleConfiguration? {
        guard !configurations.isEmpty else { return nil }
        return configurations[Self.wrap(role, count: configurations.count)]
    }

    /// Whether the role is recited in one of its preferred voices, so that its pace and standard volume apply.
    private func isPreferredVoice(forRole role: Int) -> Bool {
        guard let configuration = configuration(forRole: role) else { return false }
        return configuration.preferredVoiceNames.contains(Self.name(of: speaker(forRole: role).voice))
    }

    /// How loud the role is played unless its volume is set, from 0 to 1: its standard volume in a
    /// preferred voice, or full volume in a voice standing in.
    public func standardVolume(forRole role: Int) -> Float {
        guard isPreferredVoice(forRole: role), let configuration = configuration(forRole: role) else { return 1 }
        return configuration.standardVolume
    }

    /// How loud the role is played, from 0 to 1: its own volume, or its standard volume.
    /// A role outside the roles wraps around them.
    public func volume(forRole role: Int) -> Float {
        guard let configuration = configuration(forRole: role) else { return 1 }
        return volumes[configuration.name] ?? standardVolume(forRole: role)
    }

    /// What the role's voice's rate is multiplied by to bring it to the same pace as the others:
    /// its pace in a preferred voice, or 1 in a voice standing in.
    public func pace(forRole role: Int) -> Float {
        guard isPreferredVoice(forRole: role), let configuration = configuration(forRole: role) else { return 1 }
        return configuration.pace
    }

    /// Where the roles' volumes are kept between launches.
    public static let volumesDefaultsKey = "RoleVolumes"

    /// The roles' volumes saved in the defaults, each brought within 0 to 1. A role without a saved
    /// volume plays at its standard volume.
    public static func savedVolumes(in defaults: UserDefaults = .standard) -> [String: Float] {
        let saved = defaults.dictionary(forKey: volumesDefaultsKey) ?? [:]
        return saved.compactMapValues { value in
            (value as? NSNumber).map { min(max($0.floatValue, 0), 1) }
        }
    }

    /// Saves the volumes in the defaults, for the next launch.
    public func saveVolumes(in defaults: UserDefaults = .standard) {
        defaults.set(volumes.mapValues { NSNumber(value: $0) }, forKey: Self.volumesDefaultsKey)
    }

    /// Every voice any role can be recited in: each role's preferred voices installed, followed by
    /// any standing in for those that aren't, in the order of the roles, without repeats.
    public private(set) var availableSpeakers: [Speaker]
    /// The voices each role can be recited in, in the order of the roles.
    public private(set) var roleSpeakers: [[Speaker]]
    /// The preferred voices that aren't installed in enhanced quality or better, in the order of the roles.
    public private(set) var missingVoices: [MissingVoice]
    /// The voice for each role, in the same order as the roles.
    public var voices: [Speaker]

    /// The names of the roles.
    public var roles: [String] {
        configurations.map(\.name)
    }

    /// The names of the preferred voices that aren't installed in enhanced quality or better.
    public var missingVoiceNames: [String] {
        missingVoices.map(\.name)
    }

    /// Creates speakers for the roles, giving each its preferred voice, or another in its place.
    /// The voices are chosen from the installed voices, which are listed afresh unless given.
    public init(roles: [RoleConfiguration], installedVoices: [AVSpeechSynthesisVoice] = AVSpeechSynthesisVoice.speechVoices()) {
        configurations = roles
        let selections = Self.selections(for: roles, from: installedVoices)
        let roleSpeakers = Self.roleSpeakers(in: selections, for: roles)
        self.roleSpeakers = roleSpeakers
        availableSpeakers = Self.combined(roleSpeakers)
        missingVoices = Self.missingVoices(in: selections, for: roles)
        voices = roles.indices.map { role in
            Self.voice(forRole: role, in: selections, speakers: roleSpeakers)
        }
    }

    /// Each role's choice of voices from those installed.
    private static func selections(for roles: [RoleConfiguration], from installedVoices: [AVSpeechSynthesisVoice]) -> [VoiceSelection<AVSpeechSynthesisVoice>] {
        roles.map { VoiceSelection(installed: installedVoices, preferredNames: $0.preferredVoiceNames, language: $0.language) }
    }

    /// Each role's selection of voices, or without any voice in the role's language, the default
    /// voice for it, or else for the user's language.
    private static func roleSpeakers(in selections: [VoiceSelection<AVSpeechSynthesisVoice>], for roles: [RoleConfiguration]) -> [[Speaker]] {
        zip(selections, roles).map { selection, role in
            var speakers = selection.available.map(Speaker.init)
            if speakers.isEmpty, let voice = AVSpeechSynthesisVoice(language: role.language) ?? AVSpeechSynthesisVoice(language: nil) {
                speakers = [Speaker(voice: voice)]
            }
            guard !speakers.isEmpty else {
                fatalError("No available voices for \(role.name)")
            }
            return speakers
        }
    }

    /// The speakers of every role, in order, each once.
    private static func combined(_ roleSpeakers: [[Speaker]]) -> [Speaker] {
        var seen: Set<Speaker> = []
        var combined = roleSpeakers.flatMap { $0 }.filter { seen.insert($0).inserted }
        if combined.isEmpty, let voice = AVSpeechSynthesisVoice(language: nil) {
            combined = [Speaker(voice: voice)]
        }
        return combined
    }

    private static func missingVoices(in selections: [VoiceSelection<AVSpeechSynthesisVoice>], for roles: [RoleConfiguration]) -> [MissingVoice] {
        var seen: Set<MissingVoice> = []
        return zip(selections, roles).flatMap { selection, role in
            selection.missing.map { MissingVoice(name: $0, language: role.language) }
        }.filter { seen.insert($0).inserted }
    }

    /// The role's voice: its preferred voice, or the one standing in for it.
    private static func voice(forRole role: Int, in selections: [VoiceSelection<AVSpeechSynthesisVoice>], speakers: [[Speaker]]) -> Speaker {
        selections[role].voice(forRole: 0).map(Speaker.init) ?? speakers[role][0]
    }

    /// Chooses the voices again from those installed now, as when a preferred voice has been downloaded.
    ///
    /// A role keeps a preferred voice it has been given, but one standing in for a preferred voice,
    /// or no longer installed, is replaced with the role's voice now.
    public func refresh(installedVoices: [AVSpeechSynthesisVoice] = AVSpeechSynthesisVoice.speechVoices()) {
        let selections = Self.selections(for: configurations, from: installedVoices)
        let roleSpeakers = Self.roleSpeakers(in: selections, for: configurations)
        self.roleSpeakers = roleSpeakers
        availableSpeakers = Self.combined(roleSpeakers)
        missingVoices = Self.missingVoices(in: selections, for: configurations)
        for role in voices.indices {
            let voice = voices[role]
            guard !selections[role].isPreferred(voice.voice) || !availableSpeakers.contains(voice) else { continue }
            voices[role] = Self.voice(forRole: role, in: selections, speakers: roleSpeakers)
        }
    }

    /// The voice for the role. A role outside the roles wraps around them, and without any roles
    /// the first available voice speaks.
    public func speaker(forRole role: Int) -> Speaker {
        guard !voices.isEmpty else { return availableSpeakers[0] }
        return voices[Self.wrap(role, count: voices.count)]
    }

    /// The voices the role can be recited in, the voices in its language. A role outside the roles
    /// wraps around them, and without any roles every available voice is offered.
    public func availableSpeakers(forRole role: Int) -> [Speaker] {
        guard !roleSpeakers.isEmpty else { return availableSpeakers }
        return roleSpeakers[Self.wrap(role, count: roleSpeakers.count)]
    }

    /// How far to either side the outermost roles stand, from 0 in the centre to 1 at the edge.
    /// Short of the edge, so a little of each voice reaches the other ear, which is less tiring on headphones.
    public static let stereoWidth: Float = 0.75

    /// Where the role stands in stereo, from -1 on the left to 1 on the right: where its
    /// configuration places it, or else with the roles spread evenly from left to right in order. A
    /// single role stands in the centre, and a role outside the roles wraps around them.
    public func pan(forRole role: Int) -> Float {
        if let pan = configuration(forRole: role)?.pan {
            return min(max(pan, -1), 1)
        }
        guard configurations.count > 1 else { return 0 }
        let position = Self.wrap(role, count: configurations.count)
        return Self.stereoWidth * (2 * Float(position) / Float(configurations.count - 1) - 1)
    }

    /// The role's index among the count, wrapping around them in either direction.
    private static func wrap(_ role: Int, count: Int) -> Int {
        (role % count + count) % count
    }
}
