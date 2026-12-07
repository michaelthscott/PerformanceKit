//
//  Arranger.swift
//  PerformanceKit
//
//  Created by Michael Scott on 01/11/2026.
//

import PerformanceUtilities

/// Turns the score's interludes into events, composing a melody for each instrument.
public struct Arranger {
    public let title: String
    /// A composer for each way the score selects notes. Composers take a while to prepare, so they
    /// are prepared once, up front. Each composer moves on to its next initial note with every
    /// melody it composes.
    private var composers: [NoteSelection: Composer]

    public init(score: Score) {
        title = score.title
        var composers: [NoteSelection: Composer] = [:]
        for selection in score.noteSelections {
            composers[selection] = Composer(selection: selection)
        }
        self.composers = composers
    }

    /// The events that play the interlude, one for each instrument of each track.
    ///
    /// Each instrument's melody is composed for as long as its stretches are expected to last, taking
    /// the part as long as it's expected to take to recite. The melody repeats if they last longer.
    /// An instrument in a track that continues carries on its melody from the part before instead.
    /// - Parameters:
    ///   - interlude: An interlude of the score.
    ///   - partDuration: The expected length of the part recited in the interlude.
    ///   - melodies: Where each instrument's melody stopped in the part before, by the instrument's name.
    ///   - generator: The random number generator the melodies are composed with.
    public mutating func events<T: RandomNumberGenerator>(for interlude: Interlude, partDuration: Duration, continuing melodies: [String: Cycle<Note>] = [:], using generator: inout T) -> [Event] {
        let recitationEnd = .seconds(interlude.recitationStart) + partDuration
        var events: [Event] = []
        for track in interlude.tracks {
            let duration = track.stretches.reduce(Duration.zero) { total, stretch in
                total + max(stretch.end.expected(recitationEnd: recitationEnd) - stretch.start.expected(recitationEnd: recitationEnd), .zero)
            }
            let tempo = track.notes.tempo
            for instrument in track.instruments {
                if track.continues, let melody = melodies[instrument.name] {
                    events.append(Event(instrument: instrument, notes: melody, stretches: track.stretches, tempo: tempo))
                    continue
                }
                let assignment = composers[track.notes, default: Composer(selection: track.notes)].composeAssignment(instrument: instrument, duration: duration, using: &generator)
                events.append(Event(instrument: instrument, notes: assignment.notes, stretches: track.stretches, tempo: tempo))
            }
        }
        return events
    }

    /// The events that play the interlude, composed with the system's random number generator.
    public mutating func events(for interlude: Interlude, partDuration: Duration, continuing melodies: [String: Cycle<Note>] = [:]) -> [Event] {
        var generator = SystemRandomNumberGenerator()
        return events(for: interlude, partDuration: partDuration, continuing: melodies, using: &generator)
    }
}
