//
//  Declamation.swift
//  PerformanceKit
//
//  Created by Michael Scott on 11/11/2026.
//

import Foundation
import AVFoundation
import PerformanceMusic
import PerformanceUtilities

/// Where a part comes in the passage it belongs to, such as a line of verse or a paragraph of
/// prose, which decides how its last phrase ends and how long a pause follows it.
public enum PartPosition: Sendable, Equatable {
    /// The part is followed by another in the same passage.
    case caesura
    /// The part ends its passage.
    case end
    /// The part ends the last passage of a whole, such as a poem or a diary entry, so a longer pause follows it.
    case final

    /// Whether the part ends a passage, so that its last phrase falls.
    public var endsPassage: Bool {
        self != .caesura
    }
}

/// The punctuation that ends a word, which shapes the pause and pitch after it.
public enum WordMark: Sendable, Equatable {
    case none
    case comma
    case fullStop
    case question
    case exclamation
    /// A single `…`, which marks breaking off, trailing off or hesitating.
    case ellipsis

    public init(ending word: some StringProtocol) {
        switch word.last {
        case "…": self = .ellipsis
        case ",": self = .comma
        case ".": self = .fullStop
        case "?": self = .question
        case "!": self = .exclamation
        default: self = .none
        }
    }
}

/// The tunables of a declamation: how far the pitch moves, how much stress stands out, and how
/// long each kind of pause lasts. Pitches are in semitones, and rates multiply the voice's default rate.
public struct DeclamationStyle: Sendable, Equatable {
    /// How far the pitch rises to the first stressed word.
    public var contourDepth: Double = 3
    /// How far the pitch drifts down from the first stressed word to the last word.
    public var declination: Double = 2
    /// How far the last word falls at the end of a passage ending with a full stop or exclamation.
    public var finalFall: Double = 3
    /// How far a question to be answered yes or no rises from its last stressed word to its end.
    public var finalRise: Double = 3
    /// How far a stressed word rises above the contour.
    public var stressBoost: Double = 1.5
    /// The rate of a stressed word, relative to the base rate, slowed so that it stands out.
    public var stressRate: Float = 0.9
    /// The rate of the declamation, relative to the voice's default rate.
    public var baseRate: Float = 0.7
    /// The pause after a part that's followed by another in its passage.
    public var caesuraPause: Duration = .milliseconds(250)
    /// The pause after a part that ends its passage.
    public var endPause: Duration = .milliseconds(500)
    /// The pause after a part that ends a whole.
    public var finalPause: Duration = .milliseconds(1000)
    /// The pause after a part that ends with `…`, trailing or breaking off.
    public var trailingEllipsisPause: Duration = .milliseconds(700)
    /// The pause at a `…` within a part, a hesitation.
    public var hesitationPause: Duration = .milliseconds(450)
    /// The pause at a comma.
    public var commaPause: Duration = .milliseconds(200)
    /// The note the voice's natural pitch is taken to be, which the baseline is measured from.
    public var reference: NoteValue = .c3
    /// How much of the baseline's distance from the reference the pitch follows. The music spans
    /// more than an octave, which would take a voice far from its natural register.
    public var baselineWeight: Double = 0.5

    public static let standard = DeclamationStyle()
}

extension DeclamationStyle: Codable {
    public enum CodingKeys: String, CodingKey {
        case contourDepth, declination, finalFall, finalRise, stressBoost, stressRate, baseRate
        // The pause after a passage was once the pause after a line, and is still kept under that name.
        case caesuraPause, endPause = "lineEndPause", finalPause, trailingEllipsisPause, hesitationPause, commaPause
        case reference, baselineWeight
    }

    /// Decodes the style, taking the standard value for anything not stored, so that a style
    /// saved before a tunable was added keeps its other values.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let standard = DeclamationStyle.standard
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? container.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        contourDepth = value(.contourDepth, standard.contourDepth)
        declination = value(.declination, standard.declination)
        finalFall = value(.finalFall, standard.finalFall)
        finalRise = value(.finalRise, standard.finalRise)
        stressBoost = value(.stressBoost, standard.stressBoost)
        stressRate = value(.stressRate, standard.stressRate)
        baseRate = value(.baseRate, standard.baseRate)
        caesuraPause = value(.caesuraPause, standard.caesuraPause)
        endPause = value(.endPause, standard.endPause)
        finalPause = value(.finalPause, standard.finalPause)
        trailingEllipsisPause = value(.trailingEllipsisPause, standard.trailingEllipsisPause)
        hesitationPause = value(.hesitationPause, standard.hesitationPause)
        commaPause = value(.commaPause, standard.commaPause)
        reference = value(.reference, standard.reference)
        baselineWeight = value(.baselineWeight, standard.baselineWeight)
    }
}

extension DeclamationStyle {
    /// Where the listener's style is kept between launches.
    public static let defaultsKey = "DeclamationStyle"

    /// The style saved in the defaults, or the standard style if none has been saved or it can't be read.
    public static func saved(in defaults: UserDefaults = .standard) -> DeclamationStyle {
        guard let data = defaults.data(forKey: defaultsKey),
              let style = try? JSONDecoder().decode(DeclamationStyle.self, from: data) else {
            return .standard
        }
        return style
    }

    /// Saves the style in the defaults, for the next launch.
    public func save(in defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}

/// A word as it's to be declaimed.
public struct DeclaimedWord: Sendable, Equatable {
    /// The word as it's spoken, with its punctuation.
    public let text: String
    /// The IPA of any correct pronunciation that covers the word.
    public let ipa: String?
    public let isStressed: Bool
    public let mark: WordMark
    /// The pitch in semitones from the declamation's baseline.
    public var pitch: Double
    /// The rate, relative to the voice's default rate.
    public var rate: Float
    /// The silence after the word.
    public var pauseAfter: Duration
}

/// A part shaped for a theatrical recitation, with stressed words slowed so that they stand
/// out, pauses at punctuation and at the end of the part, and a contour that rises to the first
/// stress, drifts down, and ends according to the part's last mark and where it comes in its passage.
///
/// A `…` ending the part suspends it, holding the pitch rather than letting it fall, before a long
/// pause; a `…` within the part is a hesitation, with the pitch held across it. Through the voices,
/// `…` is the only mark that sounds different from a full stop at the end of a part, so the other
/// marks' pauses and pitches come from here rather than from the voice.
public struct Declamation: Sendable, Equatable {
    /// The note the part's pitch centres on, from the music it's recited over. It's set once the
    /// music has been composed, which is sized by how long the declamation is expected to take.
    public var baseline: NoteValue?
    /// The tunables the part was shaped with, which also place its pitch against the voice.
    public let style: DeclamationStyle
    public let position: PartPosition
    public var words: [DeclaimedWord]

    /// Words that are left unstressed, so that the stress
    /// falls on the words that carry the meaning. "a" before a `…` especially must stay the
    /// article rather than becoming the letter.
    public static let unstressedWords: Set<String> = [
        "a", "an", "the", "and", "but", "or", "nor", "of", "to", "in", "on", "at", "by", "for",
        "with", "from", "as", "if", "than", "is", "am", "are", "was", "were", "be", "been",
        "it", "its", "it's", "i", "i'm", "i'll", "i've", "i'd", "you", "he", "she", "we", "they",
        "you're", "we're", "they're", "he's", "she's", "you'll", "we'll", "they'll", "you've", "we've", "they've",
        "me", "him", "her", "us", "them", "my", "your", "his", "our", "their",
        "do", "does", "did", "have", "has", "had", "can", "will", "would", "could", "should",
        "shall", "may", "might", "must",
        // Fillers, which are heard as hesitations rather than words.
        "ah", "oh", "er", "erm", "um", "uh", "mmm",
    ]

    /// Shapes the part's string.
    /// - Parameters:
    ///   - string: The part's string.
    ///   - pronunciations: Correct pronunciations, by their ranges in the string.
    ///   - position: Where the part comes in its passage.
    ///   - baseline: The note the part's pitch centres on, if there's music to take it from.
    ///   - style: The tunables.
    public init(string: String,
         pronunciations: [CorrectPronunciation] = [],
         position: PartPosition,
         baseline: NoteValue? = nil,
         style: DeclamationStyle = .standard) {
        self.baseline = baseline
        self.style = style
        self.position = position
        let tokens = string.split(whereSeparator: \.isWhitespace)
        var words = tokens.map { token in
            let range = NSRange(token.startIndex..<token.endIndex, in: string)
            let ipa = pronunciations.first { pronunciation in
                NSIntersectionRange(range, NSRange(location: pronunciation.location, length: pronunciation.length)).length > 0
            }?.ipa
            let isStressed = Self.isStressed(token)
            return DeclaimedWord(text: String(token),
                                 ipa: ipa,
                                 isStressed: isStressed,
                                 mark: WordMark(ending: token),
                                 pitch: 0,
                                 rate: isStressed ? style.baseRate * style.stressRate : style.baseRate,
                                 pauseAfter: .zero)
        }
        Self.shapeContour(&words, position: position, style: style)
        Self.placePauses(&words, position: position, style: style)
        self.words = words
    }

    /// The word without its punctuation, lowercased, keeping apostrophes within it.
    public static func bare(_ word: some StringProtocol) -> String {
        word.trimmingCharacters(in: .punctuationCharacters.subtracting(CharacterSet(charactersIn: "'"))).lowercased()
    }

    /// Whether the word carries a stress. Function words never do; every other word does.
    public static func isStressed(_ word: some StringProtocol) -> Bool {
        let bare = bare(word)
        return !bare.isEmpty && !unstressedWords.contains(bare)
    }

    /// Rises to the first stressed word, drifts down to the last, lifts stressed words above the
    /// line, holds the pitch across marks within the part, then ends as the last mark says.
    private static func shapeContour(_ words: inout [DeclaimedWord], position: PartPosition, style: DeclamationStyle) {
        guard !words.isEmpty else { return }
        if isYesNoQuestion(words) {
            shapeQuestion(&words, style: style)
            return
        }
        let peak = words.firstIndex(where: \.isStressed) ?? 0
        let last = words.count - 1
        var line = words.indices.map { index -> Double in
            if index <= peak {
                return peak == 0 ? style.contourDepth : style.contourDepth * Double(index) / Double(peak)
            }
            return style.contourDepth - style.declination * Double(index - peak) / Double(last - peak)
        }
        // A hesitation or comma holds the pitch, so the word after it carries on where it left off.
        for index in words.indices.dropLast() where words[index].mark == .ellipsis || words[index].mark == .comma {
            line[index + 1] = line[index]
        }
        for index in words.indices {
            words[index].pitch = line[index] + (words[index].isStressed ? style.stressBoost : 0)
        }
        switch words[last].mark {
        case .ellipsis:
            // Suspended: the last word stays at the pitch of the line before it, without a fall.
            if last > 0 {
                words[last].pitch = max(words[last].pitch, line[last - 1])
            }
        case .exclamation:
            words[last].pitch += style.stressBoost
            if position.endsPassage {
                words[last].pitch -= style.finalFall
            }
        case .fullStop, .none, .comma, .question:
            // A question that opens with a question word falls like a statement; one to be
            // answered yes or no has been shaped already.
            if position.endsPassage {
                words[last].pitch -= style.finalFall
            }
        }
    }

    /// Words that open a question asking for information rather than a yes or no, which falls at
    /// its end like a statement.
    public static let questionWords: Set<String> = ["what", "where", "when", "why", "who", "whom", "whose", "which", "how"]

    /// Whether the words ask a question to be answered yes or no: they end with a question mark,
    /// and don't open with a question word.
    public static func isYesNoQuestion(_ words: [DeclaimedWord]) -> Bool {
        guard words.last?.mark == .question, let first = words.first else { return false }
        return !questionWords.contains(bare(first.text))
    }

    /// A question to be answered yes or no keeps a low, level head, so that no early word sounds
    /// like what's being asked about, then rises from its last stressed word to its end.
    private static func shapeQuestion(_ words: inout [DeclaimedWord], style: DeclamationStyle) {
        let last = words.count - 1
        let nucleus = words.lastIndex(where: \.isStressed) ?? last
        for index in words.indices {
            let stress = words[index].isStressed ? style.stressBoost : 0
            if index < nucleus {
                words[index].pitch = stress
            } else {
                // The rise starts on the nucleus and reaches its height on the last word.
                let progress = last == nucleus ? 1 : Double(index - nucleus) / Double(last - nucleus)
                words[index].pitch = stress + style.finalRise * progress
            }
        }
    }

    /// Pauses at the marks within the part, and after the part as its last mark and position say.
    private static func placePauses(_ words: inout [DeclaimedWord], position: PartPosition, style: DeclamationStyle) {
        guard let last = words.indices.last else { return }
        for index in words.indices.dropLast() {
            switch words[index].mark {
            case .ellipsis: words[index].pauseAfter = style.hesitationPause
            case .comma: words[index].pauseAfter = style.commaPause
            case .fullStop, .question, .exclamation: words[index].pauseAfter = style.commaPause * 2
            case .none: break
            }
        }
        let positionPause = switch position {
        case .caesura: style.caesuraPause
        case .end: style.endPause
        case .final: style.finalPause
        }
        words[last].pauseAfter = words[last].mark == .ellipsis ? max(positionPause, style.trailingEllipsisPause) : positionPause
    }

    /// How far in semitones the baseline moves the part from the voice's natural pitch: the
    /// baseline's distance from the style's reference note, as much of it as the style follows,
    /// or zero when there's no baseline.
    public var baselineOffset: Double {
        guard let baseline else { return 0 }
        return Double(Int(baseline.rawValue) - Int(style.reference.rawValue)) * style.baselineWeight
    }

    /// Each word's pitch in semitones from the voice's natural pitch: its pitch in the contour,
    /// moved by the baseline.
    public var pitches: [Double] {
        let offset = baselineOffset
        return words.map { $0.pitch + offset }
    }

    /// How much longer speech takes at a rate than at the voice's default rate. Slowing the rate
    /// slows the voices much less than in proportion: measured on 11/11/2026, a rate of 70% made
    /// speech only about a sixth longer, which this follows.
    public static func lengthening(atRate rate: Float) -> Double {
        pow(Double(max(rate, 0.1)), -0.43)
    }

    /// How long the declamation is expected to take: the words at the base rate, and the pauses.
    /// The music around the part is composed to last about this long.
    public var expectedDuration: Duration {
        let speaking = words.map(\.text).joined(separator: " ").speakingTime * Self.lengthening(atRate: style.baseRate)
        return words.reduce(speaking) { $0 + $1.pauseAfter }
    }

    /// The part as plain text, with each word's correct pronunciation on that word, for speaking
    /// it without the declamation's shaping.
    public var attributedString: NSAttributedString {
        let string = NSMutableAttributedString()
        for (index, word) in words.enumerated() {
            if index > 0 {
                string.append(NSAttributedString(string: " "))
            }
            let text = NSMutableAttributedString(string: word.text)
            let range = (word.text as NSString).range(of: Self.bare(word.text), options: .caseInsensitive)
            if let ipa = word.ipa, range.location != NSNotFound {
                text.addAttribute(NSAttributedString.Key(rawValue: AVSpeechSynthesisIPANotationAttribute), value: ipa, range: range)
            }
            string.append(text)
        }
        return string
    }

    /// The note the music plays most often across the events, the lowest such note when several tie,
    /// or `nil` when the events have no notes that sound. Rests aren't counted.
    public static func baseline(for events: [Event]) -> NoteValue? {
        var counts: [NoteValue: Int] = [:]
        for event in events {
            for note in event.notes.elements where !note.isRest {
                counts[note.value, default: 0] += 1
            }
        }
        return counts.max { lhs, rhs in
            lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value
        }?.key
    }
}

extension Declamation: CustomStringConvertible {
    /// A word-by-word table: the word, whether it's stressed, its pitch, rate and pause after it.
    public var description: String {
        words.map { word in
            let pitch = word.pitch.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))
            let rate = word.rate.formatted(.number.precision(.fractionLength(2)))
            let pause = word.pauseAfter == .zero ? "" : " pause \(word.pauseAfter.formatted(.units(allowed: [.milliseconds])))"
            return "\(word.text.padding(toLength: 14, withPad: " ", startingAt: 0)) \(word.isStressed ? "ˈ" : " ") \(pitch) st  ×\(rate)\(pause)"
        }.joined(separator: "\n")
    }
}
