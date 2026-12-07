//
//  RecordingSpeech.swift
//  PerformanceKit
//
//  Created by Michael Scott on 10/11/2026.
//

import Foundation
import AVFoundation
import PerformanceSpeech
import PerformanceUtilities

/// Stands in for the speech synthesizer, recording what it's asked to recite and when.
///
/// Each part takes the same length to "speak", slept at the performance's pause gate, so pausing
/// the performance holds the speech as it would real speech, and stopping it cancels the sleep.
@MainActor
public final class RecordingSpeech: SpeechSynthesizing {
    public struct Recitation: Equatable {
        /// The words recited, as the part's string.
        public let string: String
        /// The part as it was to be recited.
        public let declamation: Declamation
        public let voice: String
        /// What the voice's rate was multiplied by.
        public let pace: Float
        public let pan: Float
        public let volume: Float
        /// When the recitation started, on the clock.
        public let start: ManualClock.Instant
    }

    /// How long each part takes to speak.
    public let length: Duration
    private let clock: ManualClock
    private let gate: PauseGate
    public private(set) var recitations: [Recitation] = []
    /// The identifiers of the voices warmed up, for each warm-up.
    public private(set) var warmUps: [[String]] = []
    public private(set) var stopCount = 0

    public init(clock: ManualClock, gate: PauseGate, length: Duration = .seconds(2)) {
        self.clock = clock
        self.gate = gate
        self.length = length
    }

    public func speak(_ declamation: Declamation, in voice: AVSpeechSynthesisVoice, pace: Float, pan: Float, volume: Float) async {
        recitations.append(Recitation(string: declamation.words.map(\.text).joined(separator: " "),
                                      declamation: declamation, voice: voice.identifier, pace: pace, pan: pan, volume: volume, start: clock.now))
        try? await gate.sleep(for: length)
    }

    public func warmUp(_ voices: [AVSpeechSynthesisVoice]) {
        warmUps.append(voices.map(\.identifier))
    }

    // The performance pauses and resumes its gate itself, which holds the speech.
    public func pause() {}

    public func resume() {}

    public func stop() {
        stopCount += 1
    }
}
