//
//  SpeechSynthesizer.swift
//  PerformanceKit
//
//  Created by Michael Scott on 22/09/2026.
//

import Foundation
import AVFoundation
import os
import Synchronization

private let logger = Logger(subsystem: "PerformanceKit", category: "SpeechSynthesizer")

/// What a performance needs to recite its parts, so that tests can stand in for the synthesizer.
@MainActor
public protocol SpeechSynthesizing: AnyObject {
    /// Recites the declamation in the voice, at the pace, from where it stands in stereo and as loud
    /// as given, returning once speech has finished. Cancelling the surrounding task stops the speech.
    func speak(_ declamation: Declamation, in voice: AVSpeechSynthesisVoice, pace: Float, pan: Float, volume: Float) async
    /// Readies the voices before their first utterances.
    func warmUp(_ voices: [AVSpeechSynthesisVoice])
    /// Pauses any speech in progress, which waits until resumed or stopped.
    func pause()
    /// Continues speech from where it was paused.
    func resume()
    /// Stops any speech in progress at once.
    func stop()
}

/// Speaks utterances through an audio engine, so that each voice can stand to one side in stereo.
///
/// `AVSpeechSynthesizer` can't pan the speech it plays, so instead its speech is written to audio
/// buffers, which are played through a player node panned to where the voice stands. `speak(_:in:pan:)`
/// returns once the last buffer has been heard.
///
/// Each voice speaks through a synthesizer and a player of its own, so the voices taking turns don't
/// make one synthesizer switch voice for every utterance, which can leave its audio stuttering as it
/// starts. Only one utterance is spoken at a time, whichever voice speaks it.
///
/// Speech is paused and stopped at once, rather than at the next word, because the buffers already
/// given to a player can't be stopped at a word.
@MainActor
public final class SpeechSynthesizer: SpeechSynthesizing {
    /// The few words each voice writes, unheard, to ready it before its first utterance.
    public let warmUpText: String

    /// Creates a synthesizer that readies each voice by writing the warm-up text in it.
    public init(warmUpText: String = "Hello") {
        self.warmUpText = warmUpText
    }

    /// The synthesizer for each voice that has spoken, by the voice's identifier.
    private var synthesizers: [String: AVSpeechSynthesizer] = [:]
    /// Ends each utterance's buffers when its synthesizer finishes or cancels it. Every synthesizer
    /// shares it as their delegate, which they hold weakly.
    private let utteranceEnds = UtteranceEnds()
    /// The player for each voice that has spoken, by the voice's identifier.
    private var players: [String: AVAudioPlayerNode] = [:]
    /// Each player's stop still under way, by the voice's identifier. The voice's next utterance
    /// waits for it, so that the stop can't clear buffers scheduled after it.
    private var stopping: [String: Task<Void, Never>] = [:]
    /// The utterance being spoken, which pausing, resuming and stopping act on.
    private var current: Recitation?
    /// Whether speech is paused, so that speech starting or restarting stays paused until resumed.
    private var isPaused = false
    /// The engine is made with the first utterance, so that a performance that never speaks, such
    /// as one in a test, doesn't make an engine and watch its audio route.
    private lazy var engine: AVAudioEngine = makeEngine()
    /// Restarts the engine when a change to the audio route stops it.
    private var configurationChanges: Task<Void, Never>?

    /// Makes the engine, and starts watching for changes to its audio route.
    private func makeEngine() -> AVAudioEngine {
        let engine = AVAudioEngine()
        configurationChanges = Task { [weak self, engine] in
            for await _ in NotificationCenter.default.notifications(named: .AVAudioEngineConfigurationChange, object: engine) {
                self?.restartAfterConfigurationChange()
            }
        }
        return engine
    }

    isolated deinit {
        configurationChanges?.cancel()
    }

    /// Whether the output has two channels or more, so that voices can stand to either side.
    private var isStereo: Bool {
        engine.outputNode.outputFormat(forBus: 0).channelCount >= 2
    }

    /// The voice's synthesizer, made the first time the voice speaks.
    private func synthesizer(for voice: AVSpeechSynthesisVoice) -> AVSpeechSynthesizer {
        if let synthesizer = synthesizers[voice.identifier] {
            return synthesizer
        }
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.delegate = utteranceEnds
        synthesizers[voice.identifier] = synthesizer
        return synthesizer
    }

    /// The voice's player, connected to the main mixer in the format of its speech. A voice's
    /// first utterance attaches its player, and the player is connected again should the format change.
    private func player(for voice: AVSpeechSynthesisVoice, format: AVAudioFormat) throws -> AVAudioPlayerNode {
        let player = players[voice.identifier] ?? {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            players[voice.identifier] = player
            return player
        }()
        if engine.outputConnectionPoints(for: player, outputBus: 0).isEmpty || player.outputFormat(forBus: 0) != format {
            engine.disconnectNodeOutput(player)
            try engine.connectNode(player, to: engine.mainMixerNode, format: format)
        }
        return player
    }

    /// Recites the declamation in the given voice, returning once speech has finished.
    ///
    /// The declamation is spoken as SSML, at the voice's pace, so that its pitches, rates and
    /// pauses are heard. Should the SSML not be accepted, the part is spoken plainly instead.
    /// Cancelling the surrounding task stops the speech at once.
    /// - Parameters:
    ///   - declamation: The part as it's to be recited.
    ///   - voice: The voice to speak in.
    ///   - pace: What the declamation's rate is multiplied by, to bring the voice to the same pace as the others.
    ///   - pan: Where the voice stands in stereo, from -1 on the left to 1 on the right. It stands in
    ///     the centre when the output isn't stereo.
    ///   - volume: How loud the voice is played, from 0 to 1.
    public func speak(_ declamation: Declamation, in voice: AVSpeechSynthesisVoice, pace: Float, pan: Float, volume: Float) async {
        let ssml = SSMLRenderer.ssml(for: declamation, pace: pace)
        let utterance: AVSpeechUtterance
        if let recited = AVSpeechUtterance(ssmlRepresentation: ssml) {
            utterance = recited
        } else {
            logger.error("The SSML wasn't accepted, so the part is spoken plainly: \(ssml)")
            utterance = Self.plainUtterance(declamation.attributedString)
        }
        await speak(utterance, in: voice, pan: pan, volume: volume)
    }

    /// An utterance of the attributed string at the voice's own pitch and rate.
    private static func plainUtterance(_ attributedString: NSAttributedString) -> AVSpeechUtterance {
        let utterance = AVSpeechUtterance(attributedString: attributedString)
        utterance.pitchMultiplier = 1
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.volume = 1
        return utterance
    }

    /// Speaks the utterance in the voice, returning once speech has finished or been stopped.
    private func speak(_ utterance: AVSpeechUtterance, in voice: AVSpeechSynthesisVoice, pan: Float, volume: Float) async {
        if let current {
            stop(current)
        }
        guard !Task.isCancelled else { return }
        let synthesizer = synthesizer(for: voice)
        // A warm-up still being written would hold this utterance back until it finished.
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        utterance.voice = voice

        let (buffers, continuation) = AsyncStream.makeStream(of: SpeechBuffer.self)
        let recitation = Recitation(synthesizer: synthesizer, voiceID: voice.identifier, pan: pan, volume: volume, buffers: continuation)
        current = recitation
        // The synthesizer tells its delegate when the utterance ends, after its last buffer.
        // On the 27.3 releases, at least, that's the only sign: no empty buffer follows the last.
        utteranceEnds.watch(utterance, ending: continuation)
        // The buffers arrive off the main actor, so the callback mustn't be isolated to it. A buffer
        // without any audio, which earlier releases send, also marks the end of the utterance.
        synthesizer.write(utterance) { @Sendable buffer in
            guard let buffer = buffer as? AVAudioPCMBuffer, buffer.frameLength > 0 else {
                continuation.finish()
                return
            }
            continuation.yield(SpeechBuffer(buffer: buffer))
        }

        await withTaskCancellationHandler {
            await play(buffers, in: voice, for: recitation)
        } onCancel: {
            Task { @MainActor in self.stop(recitation) }
        }
        if current === recitation {
            current = nil
        }
    }

    /// Plays the buffers as they arrive, returning once the last of them has been heard or the
    /// recitation has been stopped.
    ///
    /// The latest buffer is held back until the next arrives, so that the last can be waited for.
    private func play(_ buffers: AsyncStream<SpeechBuffer>, in voice: AVSpeechSynthesisVoice, for recitation: Recitation) async {
        var held: AVAudioPCMBuffer?
        for await next in buffers {
            guard current === recitation else { return }
            if recitation.player == nil {
                await stopping[voice.identifier]?.value
                guard current === recitation else { return }
                do {
                    let player = try player(for: voice, format: next.buffer.format)
                    recitation.player = player
                    player.pan = isStereo ? recitation.pan : 0
                    player.volume = recitation.volume
                    try startEngine()
                } catch {
                    logger.error("Couldn't play \(voice.name): \(String(describing: error))")
                    stop(recitation)
                    return
                }
            }
            guard let player = recitation.player else { return }
            if let held {
                player.scheduleBuffer(held, atTime: nil, completionCallbackType: .dataConsumed, completionHandler: nil)
            }
            held = next.buffer
            guard play(recitation) else { return }
        }
        guard let held, let player = recitation.player, current === recitation else { return }
        // Stopping the player ends the wait as well as the buffer being heard.
        _ = await player.scheduleBuffer(held, completionCallbackType: .dataPlayedBack)
    }

    /// Plays the recitation's player unless speech is paused, returning whether it can carry on.
    /// A player that can't play stops the recitation, which would otherwise wait for it forever.
    private func play(_ recitation: Recitation) -> Bool {
        guard let player = recitation.player, !isPaused, !player.isPlaying else { return true }
        do {
            try player.playAudio()
            return true
        } catch {
            logger.error("Couldn't play the speech: \(String(describing: error))")
            stop(recitation)
            return false
        }
    }

    /// Starts the engine if it isn't running.
    private func startEngine() throws {
        guard !engine.isRunning else { return }
        try engine.start()
    }

    /// A change to the audio route, such as headphones being plugged in or out, stops the engine,
    /// so it's started again and the speech carries on, panned for the new output.
    private func restartAfterConfigurationChange() {
        guard let current, let player = current.player else { return }
        do {
            try startEngine()
        } catch {
            logger.error("Couldn't restart the speech engine: \(String(describing: error))")
            stop(current)
            return
        }
        player.pan = isStereo ? current.pan : 0
        _ = play(current)
    }

    /// Writes a few words in each voice without playing them, so that each synthesizer has its voice
    /// ready before its first utterance rather than starting it stuttering.
    ///
    /// The buffers are thrown away. This returns straight away, leaving the warm-ups to finish on
    /// their own. Nothing waits for them, and an utterance spoken in the same voice cuts its warm-up short.
    public func warmUp(_ voices: [AVSpeechSynthesisVoice]) {
        for voice in voices {
            let synthesizer = synthesizer(for: voice)
            guard !synthesizer.isSpeaking else { continue }
            let utterance = AVSpeechUtterance(string: warmUpText)
            utterance.voice = voice
            // The buffers arrive off the main actor, so the callback mustn't be isolated to it.
            synthesizer.write(utterance) { @Sendable _ in }
        }
    }

    /// Stops any speech in progress at once.
    public func stop() {
        isPaused = false
        if let current {
            stop(current)
        }
    }

    /// Stops the recitation if it's still the one being spoken, ending its `speak(_:in:pan:)`.
    private func stop(_ recitation: Recitation) {
        guard current === recitation else { return }
        current = nil
        recitation.synthesizer.stopSpeaking(at: .immediate)
        recitation.buffers.finish()
        if let player = recitation.player {
            stopPlayer(player, of: recitation.voiceID)
        }
    }

    /// Stops the player off the main actor, after any stop of it still under way. Stopping a player
    /// waits for the audio thread, which runs at a lower priority than the main thread, so the main
    /// thread mustn't wait on it. Stopping ends the recitation's wait for its last buffer.
    ///
    /// The stop runs on a queue at the audio thread's own priority, rather than in a task, because
    /// awaiting a task raises it to the priority of whatever awaits it, and a raised thread waiting on
    /// the audio thread would be a priority inversion. Resuming a continuation raises nothing.
    private func stopPlayer(_ player: AVAudioPlayerNode, of voiceID: String) {
        let previous = stopping[voiceID]
        let node = SendablePlayer(player)
        stopping[voiceID] = Task {
            await previous?.value
            await withCheckedContinuation { continuation in
                Self.stoppingQueue.async(qos: .default, flags: .enforceQoS) {
                    node.node.stop()
                    continuation.resume()
                }
            }
        }
    }

    /// Where players are stopped, at the same priority as the audio thread they wait for.
    private nonisolated static let stoppingQueue = DispatchQueue(label: "PerformanceKit.SpeechSynthesizer.stopping", qos: .default)

    /// Pauses any speech in progress at once.
    ///
    /// A paused utterance hasn't finished, so `speak(_:in:pan:)` keeps waiting until it is resumed or stopped.
    public func pause() {
        isPaused = true
        current?.player?.pause()
    }

    /// Continues speech from where it was paused.
    public func resume() {
        guard isPaused else { return }
        isPaused = false
        if let current {
            _ = play(current)
        }
    }
}

/// An utterance being spoken: the synthesizer writing it, the player playing it, and where it stands.
@MainActor
private final class Recitation {
    let synthesizer: AVSpeechSynthesizer
    /// The identifier of the voice it's spoken in, whose player plays it.
    let voiceID: String
    let pan: Float
    /// How loud the player plays it, from 0 to 1.
    let volume: Float
    /// Finishing the buffers ends the wait for any more.
    let buffers: AsyncStream<SpeechBuffer>.Continuation
    /// The voice's player, once the first buffer has arrived.
    var player: AVAudioPlayerNode?

    init(synthesizer: AVSpeechSynthesizer, voiceID: String, pan: Float, volume: Float, buffers: AsyncStream<SpeechBuffer>.Continuation) {
        self.synthesizer = synthesizer
        self.voiceID = voiceID
        self.pan = pan
        self.volume = volume
        self.buffers = buffers
    }
}

/// Ends each utterance's buffers when its synthesizer finishes or cancels it, as the synthesizer's delegate.
///
/// The synthesizer calls it off the main actor, so the utterances being watched are kept behind a lock.
/// An utterance that isn't watched, such as a warm-up, is ignored.
private final class UtteranceEnds: NSObject, AVSpeechSynthesizerDelegate, Sendable {
    private let watched = Mutex<[ObjectIdentifier: AsyncStream<SpeechBuffer>.Continuation]>([:])

    /// Finishes the buffers once the utterance ends.
    func watch(_ utterance: AVSpeechUtterance, ending buffers: AsyncStream<SpeechBuffer>.Continuation) {
        watched.withLock { $0[ObjectIdentifier(utterance)] = buffers }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        end(utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        end(utterance)
    }

    private func end(_ utterance: AVSpeechUtterance) {
        watched.withLock { $0.removeValue(forKey: ObjectIdentifier(utterance)) }?.finish()
    }
}

/// A player, handed off the main actor to be stopped. Nothing schedules on it meanwhile, as the
/// voice's next utterance waits for the stop.
private struct SendablePlayer: @unchecked Sendable {
    let node: AVAudioPlayerNode

    init(_ node: AVAudioPlayerNode) {
        self.node = node
    }
}

/// A buffer of speech, handed from the synthesizer's callback to the main actor. The synthesizer
/// doesn't touch a buffer once it has handed it over, so it's safe to send.
private struct SpeechBuffer: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
}
