//
//  Key.swift
//  PerformanceKit
//
//  Created by Michael Scott on 12/12/2026.
//

import PerformanceMusic

/// A tune's key: the home note the tune settles on, and whether it sounds bright or dark.
public struct Key: Sendable, Hashable, CustomStringConvertible {
    /// The home note, as a pitch class from C, 0, to B, 11.
    public let tonic: Int
    /// Whether the tune sounds bright, as major keys do, or dark, as minor keys do.
    public let mood: MelodicStyle.Mood

    /// The key with the home note, as semitones above C, and the mood.
    public init(tonic: Int, mood: MelodicStyle.Mood) {
        self.tonic = (tonic % 12 + 12) % 12
        self.mood = mood
    }

    /// The scale degree of the pitch: the semitones it is above the home note, from 0 to 11.
    public func degree(of value: NoteValue) -> Int {
        ((Int(value.rawValue) - tonic) % 12 + 12) % 12
    }

    public var description: String {
        let names = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
        return "\(names[tonic]) \(mood == .bright ? "major" : "minor")"
    }

    // MARK: - Working out the key

    /// How strongly each degree of a major key is felt, from Krumhansl and Kessler's listening tests.
    static let majorProfile = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
    /// How strongly each degree of a minor key is felt.
    static let minorProfile = [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]

    /// How near two correlations must be for the tune's last note to settle between them.
    static let closeCorrelation = 0.05

    /// The key that best fits the notes.
    ///
    /// How long each pitch class sounds is compared with how strongly each degree is felt in every
    /// major and minor key (the Krumhansl–Schmuckler method). Tunes usually end on their home note, so
    /// when keys fit about equally well, one whose home note is the last note is preferred. Rests are
    /// ignored.
    public static func inferred(from notes: [Note]) -> Key {
        let sounding = notes.filter { !$0.isRest }
        let lastTonic = sounding.last.map { Int($0.value.rawValue) % 12 } ?? 0
        var histogram = [Double](repeating: 0, count: 12)
        for note in sounding {
            histogram[Int(note.value.rawValue) % 12] += Double(note.duration.rawValue)
        }
        var fits: [(key: Key, correlation: Double)] = []
        for tonic in 0..<12 {
            for (mood, profile) in [(MelodicStyle.Mood.bright, majorProfile), (.dark, minorProfile)] {
                // The profile turned to start on the tonic.
                let rotated = (0..<12).map { profile[(($0 - tonic) % 12 + 12) % 12] }
                guard let correlation = correlation(histogram, rotated) else {
                    return Key(tonic: lastTonic, mood: .bright)
                }
                fits.append((Key(tonic: tonic, mood: mood), correlation))
            }
        }
        // Sorted for a choice that doesn't depend on the order tried: best fit, then bright before dark.
        fits.sort { $0.correlation != $1.correlation ? $0.correlation > $1.correlation : $0.key.mood == .bright && $1.key.mood == .dark }
        guard let best = fits.first else { return Key(tonic: lastTonic, mood: .bright) }
        let close = fits.filter { best.correlation - $0.correlation <= closeCorrelation }
        return close.first(where: { $0.key.tonic == lastTonic })?.key ?? best.key
    }

    /// Pearson's correlation of the two lists, or `nil` if either doesn't vary.
    static func correlation(_ x: [Double], _ y: [Double]) -> Double? {
        let meanX = x.reduce(0, +) / Double(x.count)
        let meanY = y.reduce(0, +) / Double(y.count)
        var covariance = 0.0, varianceX = 0.0, varianceY = 0.0
        for (a, b) in zip(x, y) {
            covariance += (a - meanX) * (b - meanY)
            varianceX += (a - meanX) * (a - meanX)
            varianceY += (b - meanY) * (b - meanY)
        }
        guard varianceX > 0, varianceY > 0 else { return nil }
        return covariance / (varianceX * varianceY).squareRoot()
    }
}
