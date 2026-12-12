//
//  SoundBank.swift
//  PerformanceKit
//
//  Created by Michael Scott on 06/04/2025.
//

import Foundation
import AVFoundation
import PerformanceUtilities

/// A failure to set up or start a sound bank.
public enum SoundBankError: Error {
    /// The bundle has no SoundFont with the resource name and suffix.
    case failedToFindSoundBank
    /// An instrument's preset couldn't be loaded from the SoundFont.
    case failedToLoadSoundBank
    /// The audio nodes couldn't be connected: the mixer to the reverb and output, or a sampler to the mixer.
    case failedToConnectNodes
    /// The audio engine couldn't be started.
    case failedToStartEngine
}

/// The audio engine and samplers used to play notes.
///
/// Each instrument has its own sampler, so instruments played at the same time each sound with
/// their own preset, and stopping a note on one instrument doesn't stop the same pitch on another.
/// The samplers are mixed together and played through a shared reverb.
///
/// The engine and its nodes are isolated to this actor, so assignments played at the same time
/// are serialised on the samplers rather than racing on them. Because the actor is `Sendable`,
/// `shared` no longer needs to be `nonisolated(unsafe)`.
public actor SoundBank {
    /// A sound bank of the General MIDI SoundFont that comes with the package, timed against the continuous clock.
    public static let shared: SoundBank = {
        do {
            return try SoundBank()
        } catch {
            fatalError(error.localizedDescription)
        }
    }()

    public let resource: String
    public let suffix: String
    public let url: URL
    /// Notes wait at this gate before sounding, and time their lengths against it, so pausing it
    /// holds a sounding note until it is resumed and stops further notes from starting.
    public nonisolated let pauseGate: PauseGate
    /// Core Audio aborts when samplers in different sound banks load presets at the same time, so
    /// presets are loaded one at a time across every sound bank, not just within this actor.
    private static let presetLoadingLock = NSLock()

    private let engine: AVAudioEngine
    private let mixer: AVAudioMixerNode
    private let reverb: AVAudioUnitReverb
    /// The sampler for each instrument that has been loaded, by the instrument's name.
    private var samplers: [String: AVAudioUnitSampler] = [:]
    /// Whether the engine was running when it was paused, and so should be restarted on resume.
    private var isEnginePaused = false

    /// The names of the instruments that have been loaded.
    public var loadedInstruments: Set<String> {
        Set(samplers.keys)
    }

    /// Creates a sound bank from a SoundFont in the bundle, timing its notes against the clock.
    ///
    /// The SoundFont is a resource rather than in an asset catalogue because we can't get an asset's
    /// URL. Without a bundle, it's the General MIDI SoundFont that comes with the package.
    public init(resource: String = "GeneralUser GS MuseScore v1.442", suffix: String = "sf2", bundle: Bundle? = nil, clock: some Clock<Duration> = ContinuousClock()) throws {
        guard let url = (bundle ?? .module).url(forResource: resource, withExtension: suffix) else {
            throw SoundBankError.failedToFindSoundBank
        }
        self.resource = resource
        self.suffix = suffix
        self.url = url
        pauseGate = PauseGate(clock: clock)

        // Build the graph locally, then adopt it, so the initialiser never touches isolated state.
        // The samplers are connected to the mixer as their instruments are loaded.
        let engine = AVAudioEngine()
        let mixer = AVAudioMixerNode()
        let reverb = AVAudioUnitReverb()
        reverb.loadFactoryPreset(.smallRoom)
        reverb.wetDryMix = 100.0
        engine.attach(mixer)
        engine.attach(reverb)
        do {
            try engine.connectNode(mixer, to: reverb, format: nil)
            try engine.connectNode(reverb, to: engine.outputNode, format: nil)
        } catch {
            throw SoundBankError.failedToConnectNodes
        }
        self.engine = engine
        self.mixer = mixer
        self.reverb = reverb
    }

    /// How loud the music is played, from 0 to 1. Every instrument is mixed at this volume before
    /// the reverb, so it holds through stopping and restarting the engine.
    public var volume: Float {
        mixer.outputVolume
    }

    /// Sets how loud the music is played, kept within 0 to 1. It's heard at once, even mid-note.
    public func setVolume(_ volume: Float) {
        mixer.outputVolume = min(max(volume, 0), 1)
    }

    /// Loads the instrument's preset into a sampler of its own.
    ///
    /// Does nothing if the instrument has already been loaded. Instruments are told apart by name,
    /// so two instruments of the same program each have a sampler.
    public func loadInstrument(_ instrument: Instrument) throws {
        guard samplers[instrument.name] == nil else { return }
        let sampler = AVAudioUnitSampler()
        engine.attach(sampler)
        // Mixer input buses can be connected while the engine is running, so instruments can be added mid-performance.
        do {
            try engine.connectNode(sampler, to: mixer, fromBus: 0, toBus: mixer.nextAvailableInputBus, format: nil)
        } catch {
            engine.detach(sampler)
            throw SoundBankError.failedToConnectNodes
        }
        let bankMSB = UInt8(kAUSampler_DefaultMelodicBankMSB)
        let bankLSB = UInt8(kAUSampler_DefaultBankLSB)
        let presetID = instrument.program.rawValue
        do {
            try Self.presetLoadingLock.withLock {
                try sampler.loadSoundBankInstrument(at: url, program: presetID, bankMSB: bankMSB, bankLSB: bankLSB)
            }
        } catch {
            engine.detach(sampler)
            throw SoundBankError.failedToLoadSoundBank
        }
        samplers[instrument.name] = sampler
    }

    /// Loads the instruments and starts the engine, so that they're ready before the first note.
    ///
    /// Otherwise each instrument loads its preset as it first plays, which can interrupt the
    /// instruments already playing and hold back its own first note.
    public func warmUp(_ instruments: some Sequence<Instrument>) throws {
        for instrument in instruments {
            try loadInstrument(instrument)
        }
        try startEngine()
    }

    public var isEngineRunning: Bool {
        engine.isRunning
    }

    /// Starts the engine if it isn't running. Does nothing while the engine is paused, so an
    /// instrument starting to play can't unpause it; only `resumeEngine()` does that.
    public func startEngine() throws {
        guard !engine.isRunning, !isEnginePaused else { return }
        do {
            try engine.start()
        } catch {
            throw SoundBankError.failedToStartEngine
        }
    }

    /// Stops the engine and releases the samplers.
    ///
    /// Stopping the engine empties the samplers' presets, and starting it again leaves them playing
    /// the sampler's default sound, so the samplers are detached and each instrument is loaded afresh
    /// when it next plays.
    public func stopEngine() {
        isEnginePaused = false
        if engine.isRunning {
            engine.stop()
        }
        for sampler in samplers.values {
            engine.detach(sampler)
        }
        samplers.removeAll()
    }

    /// Silences the engine immediately, keeping its resources so it can resume quickly.
    public func pauseEngine() {
        guard engine.isRunning else { return }
        engine.pause()
        isEnginePaused = true
    }

    /// Restarts the engine if it was running when it was paused.
    public func resumeEngine() throws {
        guard isEnginePaused else { return }
        isEnginePaused = false
        try startEngine()
    }

    /// Starts the note sounding on the instrument at the volume. Does nothing for a rest, if the
    /// instrument hasn't been loaded, or if the volume leaves the note silent, as a velocity of 0 would stop it.
    public func startNote(_ note: Note, instrument: Instrument, volume: Double = 1) {
        guard !note.isRest else { return }
        let velocity = note.on.scaled(by: volume)
        guard velocity > 0 else { return }
        samplers[instrument.name]?.startNote(note.value.rawValue, withVelocity: velocity, onChannel: 0)
    }

    /// Stops the note sounding on the instrument. Does nothing for a rest, which never sounded, or if
    /// the instrument hasn't been loaded.
    public func stopNote(_ note: Note, instrument: Instrument) {
        guard !note.isRest else { return }
        samplers[instrument.name]?.stopNote(note.value.rawValue, onChannel: 0)
    }
}

extension SoundBank {
    /// Plays the note on the instrument for the length of its duration at the tempo.
    ///
    /// This is `nonisolated` so that waiting out the note's duration doesn't block the actor,
    /// which lets notes from other instruments sound at the same time.
    /// - Note: Nothing sounds unless the instrument has been loaded and the engine started.
    public nonisolated func play(note: Note, instrument: Instrument, volume: Double = 1, tempo: Double = NoteDuration.standardTempo) async {
        await startNote(note, instrument: instrument, volume: volume)
        // Time paused doesn't count towards the note's length.
        // A cancelled sleep still falls through to `stopNote`, so a note is never left sounding.
        try? await pauseGate.sleep(for: note.duration.duration(atTempo: tempo))
        await stopNote(note, instrument: instrument)
    }

    /// Plays notes from the cycle until the specified duration has elapsed.
    /// - Parameters:
    ///   - notes: A cycle of notes.
    ///   - duration: A length of time.
    ///   - instrument: The instrument whose preset the notes are played with.
    ///   - volume: The volume between 0 and 1 that the notes' velocities are scaled by.
    ///   - tempo: How fast the notes are played, in crotchets a minute.
    /// - Returns: The notes played.
    public nonisolated func play(notes: Cycle<Note>, duration: Duration, instrument: Instrument, volume: Double = 1, tempo: Double = NoteDuration.standardTempo) async throws -> [Note] {
        var notes = notes
        return try await play(notes: &notes, instrument: instrument, volume: volume, tempo: tempo) { $0 < duration }
    }

    /// Plays notes from the cycle one after another for as long as the condition holds, leaving the
    /// cycle at the next note to play, so the melody can carry on from there.
    /// - Parameters:
    ///   - notes: A cycle of notes, moved on past the notes played.
    ///   - instrument: The instrument whose preset the notes are played with.
    ///   - volume: The volume between 0 and 1 that the notes' velocities are scaled by.
    ///   - tempo: How fast the notes are played, in crotchets a minute.
    ///   - shouldContinue: Whether to play another note, given the length of the notes played so far.
    /// - Returns: The notes played.
    public nonisolated func play(notes: inout Cycle<Note>, instrument: Instrument, volume: Double = 1, tempo: Double = NoteDuration.standardTempo, while shouldContinue: (Duration) -> Bool) async throws -> [Note] {
        try await loadInstrument(instrument)
        try await startEngine()
        var durationPlayed: Duration = .zero
        var played: [Note] = []
        while shouldContinue(durationPlayed), !Task.isCancelled {
            await pauseGate.wait()
            guard !Task.isCancelled else { break }
            let note = notes.next()
            await play(note: note, instrument: instrument, volume: volume, tempo: tempo)
            durationPlayed += note.duration.duration(atTempo: tempo)
            played.append(note)
        }
        return played
    }
}
