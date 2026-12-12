//
//  StyleExtractor.swift
//  PerformanceKit
//
//  Created by Michael Scott on 12/12/2026.
//

import PerformanceMusic
import PerformanceUtilities

/// Works out the ``MelodicStyle`` of some tunes: the tendencies they share, which keep composed
/// melodies in key, moving smoothly, pausing for breath and repeating themselves as the tunes do.
///
/// Each tune is measured in its own key, and its counts are turned into proportions, so tunes in
/// different keys add up and every tune counts equally. Bright and dark tunes are pooled separately.
/// The pooled proportions are rounded to coarse weights and percentages, so the style describes the
/// tunes together without pinning any of them down: it holds no order of notes, only which note
/// tends to follow which.
public struct StyleExtractor {
    /// How much longer than a tune's usual note a note must be to count as a pause, in a tune
    /// without written rests.
    public var longNoteFactor: Double
    /// The number of intervals in the motifs checked for repetition.
    public var motifWidth: Int
    /// The most notes counted between pauses. Longer gaps are counted as this many.
    public static let maximumSpacing = 32

    public init(longNoteFactor: Double = 2, motifWidth: Int = 3) {
        self.longNoteFactor = longNoteFactor
        self.motifWidth = motifWidth
    }

    /// The style of the tunes, or `nil` if there are none.
    public func extract(from tunes: [Tune]) -> MelodicStyle? {
        let measures = tunes.map(measure)
        let groups = MelodicStyle.Mood.allCases.compactMap { mood in
            pool(measures.filter { $0.key.mood == mood }, mood: mood)
        }
        return groups.isEmpty ? nil : MelodicStyle(groups: groups)
    }

    // MARK: - Measuring a tune

    /// One tune's tendencies, as proportions, before they're pooled.
    struct Measure {
        var key: Key
        /// The share of the tune's sounding time on each scale degree.
        var degrees: [Double]
        /// For each degree, the share of moves from it to each degree, or `nil` if it never moves on.
        var transitions: [[Double]?]
        /// After a step, a skip and a leap, the share of moves that turn back, or `nil` if there were none.
        var reversals: [Double?]
        /// The average pitch, and its spread, as fractions of the tune's range.
        var centre: Double
        var spread: Double
        var pauses: Pauses?
        /// The share of motifs that repeat an earlier one.
        var repetition: Double?

        struct Pauses {
            var kind: MelodicStyle.Pauses.Kind
            var spacing: [Int: Double]
            var lengths: [NoteDuration: Double]
            var degrees: [Double]
        }
    }

    /// The tune's tendencies.
    func measure(_ tune: Tune) -> Measure {
        let key = tune.resolvedKey
        let sounding = tune.soundingNotes.elements
        let degreeCount = MelodicStyle.degreeCount

        var degrees = [Double](repeating: 0, count: degreeCount)
        for note in sounding {
            degrees[key.degree(of: note.value)] += Double(note.duration.rawValue)
        }

        var moves = [[Double]](repeating: [Double](repeating: 0, count: degreeCount), count: degreeCount)
        for (from, to) in zip(sounding, sounding.dropFirst()) {
            moves[key.degree(of: from.value)][key.degree(of: to.value)] += 1
        }

        var turns = [Double](repeating: 0, count: 3)
        var totals = [Double](repeating: 0, count: 3)
        let semitones = zip(sounding, sounding.dropFirst()).map { Int($1.value.rawValue) - Int($0.value.rawValue) }
        for (previous, next) in zip(semitones, semitones.dropFirst()) where previous != 0 {
            let size = switch abs(previous) {
            case ...2: 0
            case 3...4: 1
            default: 2
            }
            totals[size] += 1
            if next != 0, (next > 0) != (previous > 0) {
                turns[size] += 1
            }
        }

        let (centre, spread) = register(of: sounding)
        return Measure(key: key,
                       degrees: normalised(degrees),
                       transitions: moves.map { $0.reduce(0, +) > 0 ? normalised($0) : nil },
                       reversals: zip(turns, totals).map { $1 > 0 ? $0 / $1 : nil },
                       centre: centre,
                       spread: spread,
                       pauses: pauses(in: tune, key: key),
                       repetition: repetition(in: sounding))
    }

    /// The average pitch, weighted by how long each note sounds, and the spread around it, as
    /// fractions of the way from the lowest note to the highest.
    func register(of notes: [Note]) -> (centre: Double, spread: Double) {
        guard let lowest = notes.map(\.value.rawValue).min(), let highest = notes.map(\.value.rawValue).max(), highest > lowest else {
            return (0.5, 0.25)
        }
        let range = Double(highest - lowest)
        let positions = notes.map { (position: Double($0.value.rawValue - lowest) / range, weight: Double($0.duration.rawValue)) }
        let total = positions.reduce(0) { $0 + $1.weight }
        let centre = positions.reduce(0) { $0 + $1.position * $1.weight } / total
        let variance = positions.reduce(0) { $0 + ($1.position - centre) * ($1.position - centre) * $1.weight } / total
        return (centre, variance.squareRoot())
    }

    /// Where the tune pauses: at its written rests, or if it has none, on notes much longer than its
    /// usual note. `nil` if it never pauses.
    func pauses(in tune: Tune, key: Key) -> Measure.Pauses? {
        let notes = tune.notes.elements
        let sounding = notes.filter { !$0.isRest }
        guard !sounding.isEmpty else { return nil }
        let hasRests = notes.contains(where: \.isRest)

        // Each pause: the notes played since the last, how long it lasts, and the note it comes on.
        var found: [(spacing: Int, length: NoteDuration, note: Note)] = []
        var played = 0
        var lastSounding: Note?
        var restLength: NoteDuration?
        if hasRests {
            for note in notes + [Note(value: sounding[0].value, duration: .crotchet)] {
                if note.isRest {
                    // A pause before anything is played says nothing about where the tune breathes.
                    guard lastSounding != nil else { continue }
                    restLength = max(restLength ?? note.duration, note.duration)
                    continue
                }
                if let length = restLength, let before = lastSounding, played > 0 {
                    found.append((min(played, Self.maximumSpacing), length, before))
                    played = 0
                }
                restLength = nil
                lastSounding = note
                played += 1
            }
        } else {
            let durations = sounding.map(\.duration.rawValue).sorted()
            let usual = Double(durations[durations.count / 2])
            for note in sounding {
                if Double(note.duration.rawValue) >= usual * longNoteFactor, played > 0 {
                    found.append((min(played, Self.maximumSpacing), note.duration, note))
                    played = 0
                } else {
                    played += 1
                }
            }
        }
        guard !found.isEmpty else { return nil }

        let share = 1 / Double(found.count)
        var spacing: [Int: Double] = [:]
        var lengths: [NoteDuration: Double] = [:]
        var degrees = [Double](repeating: 0, count: MelodicStyle.degreeCount)
        for pause in found {
            spacing[pause.spacing, default: 0] += share
            lengths[pause.length, default: 0] += share
            degrees[key.degree(of: pause.note.value)] += share
        }
        return Measure.Pauses(kind: hasRests ? .rests : .longNotes, spacing: spacing, lengths: lengths, degrees: degrees)
    }

    /// The share of the tune's motifs, each a few intervals and the durations of the notes they move
    /// to, that repeat one heard earlier in the tune, or `nil` if the tune is too short for any.
    func repetition(in notes: [Note]) -> Double? {
        struct Step: Hashable {
            let semitones: Int
            let duration: NoteDuration
        }
        let steps = zip(notes, notes.dropFirst()).map { Step(semitones: Int($1.value.rawValue) - Int($0.value.rawValue), duration: $1.duration) }
        guard motifWidth > 0, steps.count >= motifWidth else { return nil }
        var heard: Set<ArraySlice<Step>> = []
        var repeats = 0
        let motifs = steps.slices(width: UInt(motifWidth))
        var count = 0
        for motif in motifs {
            count += 1
            if !heard.insert(motif).inserted {
                repeats += 1
            }
        }
        return count > 0 ? Double(repeats) / Double(count) : nil
    }

    // MARK: - Pooling

    /// The group made by pooling the tunes of one mood, or `nil` if there are none.
    func pool(_ measures: [Measure], mood: MelodicStyle.Mood) -> MelodicStyle.Group? {
        guard !measures.isEmpty else { return nil }
        let degreeCount = MelodicStyle.degreeCount

        var homeNotes = [Int](repeating: 0, count: degreeCount)
        for measure in measures {
            homeNotes[measure.key.tonic] += 1
        }

        let degrees = average(measures.map(\.degrees), count: degreeCount)
        let transitions = (0..<degreeCount).map { row in
            MelodicStyle.weights(average(measures.compactMap { $0.transitions[row] }, count: degreeCount))
        }
        // Without any moves of a size to go by, fall back on how melodies usually behave: a step
        // carries on as often as not, and the bigger the jump, the more often it turns back.
        let usualReversals = [0.4, 0.5, 0.7]
        let reversals = (0..<3).map { size in
            let known = measures.compactMap { $0.reversals[size] }
            let proportion = known.isEmpty ? usualReversals[size] : known.reduce(0, +) / Double(known.count)
            return MelodicStyle.percentage(proportion, step: 10)
        }
        let centre = measures.map(\.centre).reduce(0, +) / Double(measures.count)
        let spread = measures.map(\.spread).reduce(0, +) / Double(measures.count)
        let register = MelodicStyle.Register(centre: MelodicStyle.percentage(centre, step: 5),
                                             spread: max(MelodicStyle.percentage(spread, step: 5), 10))
        let repeats = measures.compactMap(\.repetition)
        let repetition = repeats.isEmpty ? 0 : MelodicStyle.percentage(repeats.reduce(0, +) / Double(repeats.count), step: 5)

        return MelodicStyle.Group(mood: mood,
                                  tuneCount: measures.count,
                                  homeNotes: homeNotes,
                                  degrees: MelodicStyle.weights(degrees),
                                  transitions: transitions,
                                  reversals: reversals,
                                  register: register,
                                  pauses: pooledPauses(measures.compactMap(\.pauses)),
                                  repetition: repetition)
    }

    /// The tunes' pauses pooled. Written rests are preferred to long notes, as they're what the
    /// tunes' writer meant, so if any tune has rests, only the tunes with rests are pooled.
    func pooledPauses(_ pauses: [Measure.Pauses]) -> MelodicStyle.Pauses? {
        let written = pauses.filter { $0.kind == .rests }
        let chosen = written.isEmpty ? pauses : written
        guard let kind = chosen.first?.kind else { return nil }
        let count = Double(chosen.count)

        var spacing: [Int: Double] = [:]
        var lengths: [NoteDuration: Double] = [:]
        for pause in chosen {
            pause.spacing.forEach { spacing[$0, default: 0] += $1 / count }
            pause.lengths.forEach { lengths[$0, default: 0] += $1 / count }
        }
        let spacingValues = spacing.keys.sorted()
        let lengthValues = lengths.keys.sorted()
        let spacingShares = zip(spacingValues, MelodicStyle.weights(spacingValues.map { spacing[$0] ?? 0 }))
            .filter { $1 > 0 }
            .map { MelodicStyle.Share(value: $0, weight: $1) }
        let lengthShares = zip(lengthValues, MelodicStyle.weights(lengthValues.map { lengths[$0] ?? 0 }))
            .filter { $1 > 0 }
            .map { MelodicStyle.Share(value: $0, weight: $1) }
        let degrees = MelodicStyle.weights(average(chosen.map(\.degrees), count: MelodicStyle.degreeCount))
        return MelodicStyle.Pauses(kind: kind, spacing: spacingShares, lengths: lengthShares, degrees: degrees)
    }

    // MARK: - Arithmetic

    /// The values divided by their total, so they add up to 1, or left as they are if they're all 0.
    func normalised(_ values: [Double]) -> [Double] {
        let total = values.reduce(0, +)
        return total > 0 ? values.map { $0 / total } : values
    }

    /// The element-by-element average of the lists, each `count` long, or zeros if there are none.
    func average(_ lists: [[Double]], count: Int) -> [Double] {
        guard !lists.isEmpty else { return [Double](repeating: 0, count: count) }
        return (0..<count).map { index in
            lists.reduce(0) { $0 + $1[index] } / Double(lists.count)
        }
    }
}
