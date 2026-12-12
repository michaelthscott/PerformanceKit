//
//  MelodicStyle.swift
//  PerformanceKit
//
//  Created by Michael Scott on 12/12/2026.
//

import PerformanceUtilities

/// The character of some tunes, as tendencies shared across them rather than anything of a tune
/// itself: which notes of the scale they use, how they move between them, where they sit, where they
/// pause, and how much they repeat themselves.
///
/// Everything is measured from each tune's home note, so tunes in different keys add up, and each
/// tune counts equally, however long it is. Bright (major-like) and dark (minor-like) tunes are kept
/// in separate ``Group``s, as blending them would give melodies that can't decide which they are.
///
/// Weights run from 0, never or almost never, to ``maximumWeight``, the most common, and are rounded
/// so that they describe the style without pinning down any tune.
public struct MelodicStyle: Sendable, Hashable, Codable {
    /// Whether tunes sound bright, as major keys do, or dark, as minor keys do.
    public enum Mood: String, Sendable, Hashable, Codable, CaseIterable {
        case bright
        case dark
    }

    /// The highest weight, given to the most common choice.
    public static let maximumWeight = 9

    /// The notes in an octave, and so the number of scale degrees measured.
    public static let degreeCount = 12

    /// A value and how common it is.
    public struct Share<Value: Sendable & Hashable & Codable>: Sendable, Hashable, Codable {
        public let value: Value
        public let weight: Int

        public init(value: Value, weight: Int) {
            self.value = value
            self.weight = weight
        }
    }

    /// Where in their range the tunes spend their time.
    public struct Register: Sendable, Hashable, Codable {
        /// The average pitch, as a percentage of the way from the lowest note to the highest.
        public let centre: Int
        /// How widely the pitches spread around the centre, as a percentage of the range.
        public let spread: Int

        public init(centre: Int, spread: Int) {
            self.centre = centre
            self.spread = spread
        }
    }

    /// Where the tunes pause for breath.
    public struct Pauses: Sendable, Hashable, Codable {
        /// What the pauses are.
        public enum Kind: String, Sendable, Hashable, Codable {
            /// Rests written in the tunes: the melody falls silent.
            case rests
            /// Notes much longer than the tune's usual notes, found in tunes without written rests:
            /// the melody holds a note.
            case longNotes
        }

        public let kind: Kind
        /// How many notes are played between one pause and the next.
        public let spacing: [Share<Int>]
        /// How long the pauses last: the rests, or the long notes.
        public let lengths: [Share<NoteDuration>]
        /// The scale degrees of the notes the tunes pause on: the note before a rest, or the long note.
        public let degrees: [Int]

        public init(kind: Kind, spacing: [Share<Int>], lengths: [Share<NoteDuration>], degrees: [Int]) {
            self.kind = kind
            self.spacing = spacing
            self.lengths = lengths
            self.degrees = degrees
        }
    }

    /// The style of the tunes of one mood.
    public struct Group: Sendable, Hashable, Codable {
        /// Whether the tunes are bright or dark.
        public let mood: Mood
        /// How many tunes the group was made from, which decides how often it's chosen.
        public let tuneCount: Int
        /// How many of the tunes have each home note, from C, 0, to B, 11.
        public let homeNotes: [Int]
        /// How much each scale degree is used, counting semitones up from the home note, 0 to 11.
        public let degrees: [Int]
        /// For each scale degree, how often each degree follows it.
        public let transitions: [[Int]]
        /// How often, as a percentage, the melody turns back the other way after a step of 1 or 2
        /// semitones, a skip of 3 or 4, and a leap of 5 or more.
        public let reversals: [Int]
        /// Where in their range the tunes spend their time.
        public let register: Register
        /// Where the tunes pause, or `nil` if they never do.
        public let pauses: Pauses?
        /// The percentage of short motifs that repeat one heard earlier in the same tune.
        public let repetition: Int

        public init(mood: Mood,
                    tuneCount: Int,
                    homeNotes: [Int],
                    degrees: [Int],
                    transitions: [[Int]],
                    reversals: [Int],
                    register: Register,
                    pauses: Pauses?,
                    repetition: Int) {
            self.mood = mood
            self.tuneCount = tuneCount
            self.homeNotes = homeNotes
            self.degrees = degrees
            self.transitions = transitions
            self.reversals = reversals
            self.register = register
            self.pauses = pauses
            self.repetition = repetition
        }

        /// What's wrong with the group, or `nil` if it can be composed from.
        var problem: String? {
            let degreeCount = MelodicStyle.degreeCount
            let weights = 0...MelodicStyle.maximumWeight
            let percentages = 0...100
            guard tuneCount > 0 else { return "A group has no tunes" }
            guard homeNotes.count == degreeCount, homeNotes.allSatisfy({ $0 >= 0 }), homeNotes.contains(where: { $0 > 0 }) else {
                return "A group's home notes must be \(degreeCount) counts, not all 0"
            }
            guard degrees.count == degreeCount, degrees.allSatisfy(weights.contains) else {
                return "A group's degrees must be \(degreeCount) weights"
            }
            guard transitions.count == degreeCount, transitions.allSatisfy({ $0.count == degreeCount && $0.allSatisfy(weights.contains) }) else {
                return "A group's transitions must be \(degreeCount) rows of \(degreeCount) weights"
            }
            guard reversals.count == 3, reversals.allSatisfy(percentages.contains) else {
                return "A group's reversals must be 3 percentages"
            }
            guard percentages.contains(register.centre), percentages.contains(register.spread) else {
                return "A group's register must be percentages"
            }
            guard percentages.contains(repetition) else {
                return "A group's repetition must be a percentage"
            }
            if let pauses {
                guard !pauses.spacing.isEmpty, pauses.spacing.allSatisfy({ $0.value > 0 && weights.contains($0.weight) }),
                      pauses.spacing.contains(where: { $0.weight > 0 }) else {
                    return "A group's pause spacing must be weighted counts of notes"
                }
                guard !pauses.lengths.isEmpty, pauses.lengths.allSatisfy({ weights.contains($0.weight) }),
                      pauses.lengths.contains(where: { $0.weight > 0 }) else {
                    return "A group's pause lengths must be weighted durations"
                }
                guard pauses.degrees.count == degreeCount, pauses.degrees.allSatisfy(weights.contains) else {
                    return "A group's pause degrees must be \(degreeCount) weights"
                }
            }
            return nil
        }
    }

    /// The groups, one for each mood the tunes had.
    public let groups: [Group]

    /// A style of the groups.
    /// - Precondition: There's at least one group.
    public init(groups: [Group]) {
        precondition(!groups.isEmpty, "A melodic style needs at least one group")
        self.groups = groups
    }

    /// What's wrong with the style, or `nil` if it can be composed from.
    var problem: String? {
        guard !groups.isEmpty else { return "A melodic style needs at least one group" }
        return groups.lazy.compactMap(\.problem).first
    }

    // MARK: - Rounding

    /// Proportions turned into weights from 0 to ``maximumWeight``, the largest proportion getting the
    /// highest weight. Rare choices round to 0, which is part of what keeps a tune from being pinned down.
    public static func weights(_ proportions: [Double]) -> [Int] {
        guard let largest = proportions.max(), largest > 0 else {
            return proportions.map { _ in 0 }
        }
        return proportions.map { Int((Double(maximumWeight) * $0 / largest).rounded()) }
    }

    /// A proportion, from 0 to 1, as a percentage rounded to the nearest `step`.
    public static func percentage(_ proportion: Double, step: Int) -> Int {
        let percentage = min(max(proportion, 0), 1) * 100
        return min(Int((percentage / Double(step)).rounded()) * step, 100)
    }
}

extension MelodicStyle.Group {
    /// How likely a weight makes a choice, from 0 to 1. A weight of 0 still leaves a slim chance, so
    /// that the melody is never stuck.
    static func likelihood(_ weight: Int) -> Double {
        (Double(weight) + 0.1) / (Double(MelodicStyle.maximumWeight) + 0.1)
    }

    /// The scale degree of the MIDI note number, counting semitones up from the home note.
    static func degree(of value: Int, tonic: Int) -> Int {
        ((value - tonic) % MelodicStyle.degreeCount + MelodicStyle.degreeCount) % MelodicStyle.degreeCount
    }

    /// How likely the melody is to turn back after a move of the size, in semitones, from 0 to 1.
    func reversal(after semitones: Int) -> Double {
        let index = switch abs(semitones) {
        case ...2: 0
        case 3...4: 1
        default: 2
        }
        return min(max(Double(reversals[index]) / 100, 0.05), 0.95)
    }
}
