//
//  EventPlayerTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 06/12/2026.
//

import Testing
@testable import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

/// Events played on a manual clock, so their timing can be checked exactly and without waiting.
struct EventPlayerTests {
    let clock = ManualClock()
    let soundBank: SoundBank

    init() async throws {
        soundBank = try SoundBank(clock: clock)
        // Loading the preset takes longer than the clock waits for the music to reach its next
        // sleep, so it's loaded before anything is timed.
        try await soundBank.warmUp([Instrument.viola])
    }

    /// Crotchets on the viola, silent so that the tests make no sound.
    private func event(_ stretches: [Stretch], tempo: Double = NoteDuration.standardTempo) -> Event {
        Event(instrument: .viola, notes: Cycle(elements: [Note(value: .a2, duration: .crotchet)]), stretches: stretches.map {
            Stretch(start: $0.start, end: $0.end, volume: 0)
        }, tempo: tempo)
    }

    /// An intermission lasts its length when its music finishes first.
    @Test func testIntermissionLastsItsLength() async {
        let events = [event([Stretch(start: .seconds(0), end: .seconds(2))])]
        let soundBank = soundBank
        let elapsed = await clock.measure {
            await EventPlayer.playIntermission(events, lasting: .seconds(5), on: soundBank)
        }
        #expect(elapsed == .seconds(5), "\(elapsed)")
        await soundBank.stopEngine()
    }

    /// An intermission lasts until its music finishes when that's later than its length.
    @Test func testIntermissionLastsUntilItsMusicFinishes() async {
        let events = [event([Stretch(start: .seconds(1), end: .seconds(4))])]
        let soundBank = soundBank
        let elapsed = await clock.measure {
            await EventPlayer.playIntermission(events, lasting: .seconds(2), on: soundBank)
        }
        #expect(elapsed == .seconds(4), "\(elapsed)")
        await soundBank.stopEngine()
    }

    /// A stretch to a second after the recitation plays whole notes until the recitation has
    /// finished, then a second's worth more. The recitation ends part-way through a note, at 2.5s,
    /// so that note plays out to 3s, and the last ends at 4s.
    @Test func testPlaysUntilAfterTheRecitation() async {
        let clock = clock
        let soundBank = soundBank
        let events = [event([Stretch(start: .seconds(0), end: .afterRecitation(seconds: 1))])]
        let elapsed = await clock.measure {
            let recitation = Task<Void, Never> { try? await soundBank.pauseGate.sleep(for: .milliseconds(2500)) }
            let melodies = await EventPlayer.play(events, on: soundBank, alongside: recitation)
            #expect(melodies.keys.sorted() == [Instrument.viola.name])
        }
        #expect(elapsed == .seconds(4), "\(elapsed)")
        await soundBank.stopEngine()
    }

    /// At twice the tempo, a stretch ending on a crotchet's boundary ends on time with twice as many notes.
    @Test func testPlaysAtTheEventsTempo() async {
        let soundBank = soundBank
        let events = [event([Stretch(start: .seconds(0), end: .seconds(3))], tempo: 120)]
        let elapsed = await clock.measure {
            await EventPlayer.playIntermission(events, lasting: .zero, on: soundBank)
        }
        #expect(elapsed == .seconds(3), "\(elapsed)")
        await soundBank.stopEngine()
    }
}
