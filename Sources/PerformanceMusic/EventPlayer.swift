//
//  EventPlayer.swift
//  PerformanceKit
//
//  Created by Michael Scott on 17/01/2024.
//

import Foundation
import os
import Synchronization
import PerformanceUtilities

private let logger = Logger(subsystem: "PerformanceKit", category: "EventPlayer")

/// Plays the events of a cue on a sound bank, each instrument in a task of its own, around a recitation.
///
/// Everything here is `nonisolated`, so the music plays off the main actor while the part is recited
/// on it. Time spent paused at the sound bank's pause gate doesn't count towards any stretch or rest.
public enum EventPlayer {
    /// Plays an intermission's events together, returning once they've finished and its length has
    /// passed. Time paused doesn't count towards it.
    public static func playIntermission(_ events: [Event], lasting length: Duration, on soundBank: SoundBank) async {
        guard !events.isEmpty || length > .zero else { return }
        // Nothing is recited in an intermission, so nothing in it waits for a recitation.
        let noRecitation = Task<Void, Never> {}
        async let rest: Void = { try? await soundBank.pauseGate.sleep(for: length) }()
        _ = await play(events, on: soundBank, alongside: noRecitation)
        await rest
    }

    /// Plays the events together, from the start of the cue, returning once they've all finished.
    /// - Parameters:
    ///   - events: The events to play.
    ///   - soundBank: The sound bank to play on.
    ///   - recitation: The recitation that times counted from the end of the recitation wait for.
    /// - Returns: Where each instrument's melody stopped, by the instrument's name, so that the next
    ///   part can carry it on.
    public static func play(_ events: [Event], on soundBank: SoundBank, alongside recitation: Task<Void, Never>) async -> [String: Cycle<Note>] {
        let recited = Flag()
        return await withTaskGroup(of: (String, Cycle<Note>)?.self) { group in
            group.addTask {
                await recitation.value
                recited.set()
                return nil
            }
            for event in events {
                group.addTask {
                    (event.instrument.name, await play(event, on: soundBank, alongside: recitation, recited: recited))
                }
            }
            var melodies: [String: Cycle<Note>] = [:]
            for await case let (instrument, melody)? in group {
                melodies[instrument] = melody
            }
            return melodies
        }
    }

    /// Plays the event's stretches in turn, carrying its melody on from one to the next.
    ///
    /// Each note is played in full, so a stretch can run past its end by part of a note; the instrument
    /// makes that up by starting the next stretch, or waiting out the gap before it, that much later.
    /// - Returns: The melody, moved on past the notes played.
    private static func play(_ event: Event, on soundBank: SoundBank, alongside recitation: Task<Void, Never>, recited: Flag) async -> Cycle<Note> {
        var notes = event.notes
        let instrument = event.instrument
        let tempo = event.tempo
        // Where the instrument has reached in the cue, and how far its last note ran past it.
        var position = Moment.seconds(0)
        var overrun = Duration.zero
        do {
            for stretch in event.stretches {
                // Wait out any gap since the last stretch.
                switch (position, stretch.start) {
                case (.seconds(let from), .seconds(let to)), (.afterRecitation(let from), .afterRecitation(let to)):
                    let gap = Duration.seconds(to - from)
                    try await soundBank.pauseGate.sleep(for: gap - overrun)
                    overrun = max(overrun - gap, .zero)
                case (.seconds, .afterRecitation(let seconds)):
                    await recitation.value
                    overrun = .zero
                    try await soundBank.pauseGate.sleep(for: .seconds(seconds))
                case (.afterRecitation, .seconds):
                    // The score reader doesn't allow a time from the start after one from the end.
                    break
                }
                // Play the stretch.
                let length: Duration
                switch (stretch.start, stretch.end) {
                case (.seconds(let from), .seconds(let to)), (.afterRecitation(let from), .afterRecitation(let to)):
                    length = .seconds(to - from) - overrun
                case (.seconds, .afterRecitation(let seconds)):
                    _ = try await soundBank.play(notes: &notes, instrument: instrument, volume: stretch.volume, tempo: tempo) { _ in !recited.isSet }
                    length = .seconds(seconds)
                case (.afterRecitation, .seconds):
                    length = .zero
                }
                let played = try await soundBank.play(notes: &notes, instrument: instrument, volume: stretch.volume, tempo: tempo) { $0 < length }
                overrun = max(played.reduce(Duration.zero) { $0 + $1.duration.duration(atTempo: tempo) } - length, .zero)
                position = stretch.end
                guard !Task.isCancelled else { break }
            }
        } catch is CancellationError {
        } catch {
            logger.error("Couldn't play \(instrument): \(String(describing: error))")
        }
        return notes
    }
}

/// Whether something has happened, which any task can check without waiting for it.
private final class Flag: Sendable {
    private let state = Mutex(false)

    var isSet: Bool {
        state.withLock { $0 }
    }

    func set() {
        state.withLock { $0 = true }
    }
}
