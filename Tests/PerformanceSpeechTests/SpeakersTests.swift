//
//  SpeakersTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 27/11/2023.
//

import Testing
import Foundation
@testable import PerformanceSpeech
import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport
import AVFoundation

extension RoleConfiguration {
    /// The roles The Ballad of Connaught Square is recited in: the enhanced Daniel and Arthur, in
    /// British English, at the paces and volumes measured on 11/11/2026.
    static let first = RoleConfiguration(name: "First", language: "en-GB", preferredVoiceNames: ["Daniel"], pace: 1, standardVolume: 0.63)
    static let second = RoleConfiguration(name: "Second", language: "en-GB", preferredVoiceNames: ["Arthur"], pace: 0.65, standardVolume: 1)

    /// A role in British English with no preferred voice of its own, so it takes the first voice available.
    static func british(_ name: String) -> RoleConfiguration {
        RoleConfiguration(name: name, language: "en-GB", preferredVoiceNames: [])
    }
}

extension Speakers {
    /// The installed voices, listed once for all the tests. Each listing queries the system's voice
    /// database, which on the simulator logs a burst of errors every time.
    private static let installedVoices = AVSpeechSynthesisVoice.speechVoices()

    /// Speakers for the roles, from the installed voices listed once for all the tests.
    static func cached(roles: [RoleConfiguration] = [.first, .second]) -> Speakers {
        Speakers(roles: roles, installedVoices: installedVoices)
    }
}

/// The installed voices differ between machines, devices and OS versions: one Mac has
/// [Arthur, Daniel, Eddy, Flo, Grandma, Grandpa, Martha, Reed, Rocko, Sandy, Shelley] while
/// another has only [Daniel, Eddy, Flo, Grandma, Grandpa, Reed, Rocko, Sandy, Shelley], and a
/// device may have just [Daniel]. These check how the speakers are selected from whatever is
/// installed rather than naming individual voices.
///
/// Listing the voices blocks on the accessibility framework, so the tests run on the main actor,
/// one at a time. Run in parallel, a dozen of them block every thread in the concurrency pool, and
/// the run hangs.
@MainActor
struct SpeakersTests {
    let speakers = Speakers.cached()

    /// The voices installed here, chosen for the role as the speakers choose them.
    private func selection(for role: RoleConfiguration) -> VoiceSelection<AVSpeechSynthesisVoice> {
        VoiceSelection(installed: AVSpeechSynthesisVoice.speechVoices(), preferredNames: role.preferredVoiceNames, language: role.language)
    }

    /// The available speakers are each role's preferred voices installed, followed by any standing
    /// in for those that aren't, without repeats. Created without the cache, as an app creates them.
    @Test func testAvailableSpeakers() {
        let speakers = Speakers(roles: [.first, .second])
        let first = selection(for: .first)
        let second = selection(for: .second)
        if !first.available.isEmpty {
            #expect(speakers.availableSpeakers(forRole: 0).map(\.id) == first.available.map(\.identifier))
            var seen: Set<String> = []
            let combined = (first.available + second.available).map(\.identifier).filter { seen.insert($0).inserted }
            #expect(speakers.availableSpeakers.map(\.id) == combined)
        }
        #expect(speakers.missingVoiceNames == first.missing + second.missing)
        #expect(speakers.availableSpeakers.isEmpty == false)
    }

    /// A missing voice is listed with the language of the role it was preferred for.
    @Test func testMissingVoicesKeepTheirLanguage() {
        let irish = RoleConfiguration(name: "Teddy", language: "en-IE", preferredVoiceNames: ["Nobody"])
        let speakers = Speakers.cached(roles: [irish])
        #expect(speakers.missingVoices == [MissingVoice(name: "Nobody", language: "en-IE")])
    }

    /// Each role's standard volume is above silent and none above full, since a player can't play louder.
    @Test func testVolumesMatchTheVoicesWithoutBoostingAny() {
        for role in [RoleConfiguration.first, .second] {
            #expect(role.standardVolume > 0 && role.standardVolume <= 1)
        }
    }

    /// A role without a volume of its own plays at its standard volume and pace in its preferred
    /// voice, and at full volume and its own pace in a voice standing in.
    @Test func testRolesStartAtTheirStandardVolumes() {
        let speakers = Speakers.cached()
        for role in speakers.roles.indices {
            let configuration = speakers.configurations[role]
            let isPreferred = configuration.preferredVoiceNames.contains(Speakers.name(of: speakers.speaker(forRole: role).voice))
            #expect(speakers.volume(forRole: role) == (isPreferred ? configuration.standardVolume : 1))
            #expect(speakers.pace(forRole: role) == (isPreferred ? configuration.pace : 1))
        }
    }

    /// Two roles in the same voice can be played at different volumes.
    @Test func testEachRolesVolumeIsItsOwn() {
        let speakers = Speakers.cached()
        speakers.voices[1] = speakers.voices[0]
        speakers.volumes[speakers.roles[0]] = 0.25
        #expect(speakers.volume(forRole: 0) == 0.25)
        #expect(speakers.volume(forRole: 1) == speakers.standardVolume(forRole: 1))
    }

    /// Clearing a role's volume returns it to its standard volume.
    @Test func testClearingARolesVolumeRestoresItsStandardVolume() {
        let speakers = Speakers.cached()
        speakers.volumes[speakers.roles[0]] = 0.1
        speakers.volumes[speakers.roles[0]] = nil
        #expect(speakers.volume(forRole: 0) == speakers.standardVolume(forRole: 0))
    }

    /// A role outside the roles wraps around them for its volume, as for its voice.
    @Test func testVolumesWrap() {
        let speakers = Speakers.cached()
        speakers.volumes[speakers.roles[0]] = 0.3
        #expect(speakers.volume(forRole: 2) == 0.3)
    }

    /// Defaults of their own, so that the tests leave the app's saved volumes alone.
    private func testDefaults() throws -> UserDefaults {
        let name = "SpeakersTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func testSavesAndRestoresTheRolesVolumes() throws {
        let defaults = try testDefaults()
        let speakers = Speakers.cached()
        speakers.volumes["First"] = 0.4
        speakers.saveVolumes(in: defaults)
        #expect(Speakers.savedVolumes(in: defaults) == ["First": 0.4])
    }

    /// Without saved volumes the roles play at their standard volumes, and a saved volume
    /// out of range is brought back within it.
    @Test func testRestoresNoVolumesWhenNoneAreSavedAndClampsThemWhenTheyAre() throws {
        let defaults = try testDefaults()
        #expect(Speakers.savedVolumes(in: defaults).isEmpty)
        defaults.set(["Second": 1.5, "First": -1], forKey: Speakers.volumesDefaultsKey)
        #expect(Speakers.savedVolumes(in: defaults) == ["Second": 1, "First": 0])
    }

    /// The speakers have a voice for each role.
    @Test func testRoles() {
        #expect(speakers.roles == ["First", "Second"])
        #expect(speakers.voices.count == 2)
    }

    /// Each role has its voice from its selection.
    @Test func testRolesHaveTheirVoices() throws {
        for (role, configuration) in speakers.configurations.enumerated() {
            let selection = selection(for: configuration)
            try #require(!selection.available.isEmpty)
            #expect(speakers.speaker(forRole: role).id == selection.voice(forRole: 0)?.identifier)
        }
    }

    /// Roles without preferred voices of their own each take the first voice in their language.
    @Test func testRolesWithoutPreferredVoicesTakeTheFirstAvailable() throws {
        let speakers = Speakers.cached(roles: ["A", "B", "C"].map(RoleConfiguration.british))
        let selection = selection(for: .british("A"))
        try #require(!selection.available.isEmpty)
        #expect(speakers.voices.map(\.id) == Array(repeating: selection.available[0].identifier, count: 3))
    }

    /// Refreshing keeps the voices when nothing has been installed or removed.
    @Test func testRefreshingWithTheSameVoicesKeepsThem() {
        let speakers = Speakers.cached()
        let before = speakers.voices
        speakers.refresh()
        #expect(speakers.voices == before)
    }

    /// A role outside the roles wraps around them.
    @Test func testRolesWrap() {
        #expect(speakers.speaker(forRole: 2) == speakers.speaker(forRole: 0))
        #expect(speakers.speaker(forRole: -1) == speakers.speaker(forRole: 1))
    }

    /// Without any roles, the first available voice speaks.
    @Test func testNoRoles() throws {
        let speakers = Speakers.cached(roles: [])
        #expect(speakers.voices.isEmpty)
        #expect(speakers.speaker(forRole: 3) == (try #require(speakers.availableSpeakers.first)))
    }

    /// Two roles stand at either side, the first on the left.
    @Test func testTwoRolesStandEitherSide() {
        #expect(speakers.pan(forRole: 0) == -Speakers.stereoWidth)
        #expect(speakers.pan(forRole: 1) == Speakers.stereoWidth)
        #expect(Speakers.stereoWidth > 0 && Speakers.stereoWidth <= 1)
    }

    /// More roles are spread evenly from left to right, the outermost at the stereo width.
    @Test func testRolesAreSpreadEvenly() {
        let speakers = Speakers.cached(roles: ["A", "B", "C"].map(RoleConfiguration.british))
        #expect(speakers.pan(forRole: 0) == -Speakers.stereoWidth)
        #expect(speakers.pan(forRole: 1) == 0)
        #expect(speakers.pan(forRole: 2) == Speakers.stereoWidth)
    }

    /// A role stands where its configuration places it, kept within the stereo field.
    @Test func testARoleCanBePlaced() {
        var left = RoleConfiguration.british("Left")
        left.pan = -0.5
        var beyond = RoleConfiguration.british("Beyond")
        beyond.pan = 2
        let speakers = Speakers.cached(roles: [left, beyond])
        #expect(speakers.pan(forRole: 0) == -0.5)
        #expect(speakers.pan(forRole: 1) == 1)
    }

    /// A single role, or none, stands in the centre.
    @Test func testASingleRoleStandsInTheCentre() {
        #expect(Speakers.cached(roles: [.british("Only")]).pan(forRole: 0) == 0)
        #expect(Speakers.cached(roles: []).pan(forRole: 3) == 0)
    }

    /// A role outside the roles stands where the role it wraps around to stands.
    @Test func testPansWrap() {
        #expect(speakers.pan(forRole: 2) == speakers.pan(forRole: 0))
        #expect(speakers.pan(forRole: -1) == speakers.pan(forRole: 1))
    }

    /// Choosing a voice for a role changes who speaks for it.
    @Test func testChoosingAVoice() throws {
        let last = try #require(speakers.availableSpeakers.last)
        speakers.voices[0] = last
        #expect(speakers.speaker(forRole: 0) == last)
    }
}
