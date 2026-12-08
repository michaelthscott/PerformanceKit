//
//  NoteDuration.swift
//  PerformanceKit
//
//  Created by Michael Scott on 07/12/2023.
//

import PerformanceUtilities

/// The duration of a note in standard musical terminology.
///
/// The raw value is the duration in microseconds.
public enum NoteDuration: UInt32, Sendable {
    case breve = 8000000
    case semibreve = 4000000
    case dottedMinim = 3000000
    case minim = 2000000
    case dottedCrotchet = 1500000
    case crotchet = 1000000
    case quaver = 500000
	
	/// How long a note lasts at the standard tempo.
	public var duration: Duration {
		.seconds(Double(rawValue) / 1000000.00)
	}

    /// How long a note lasts at the standard tempo, made from the raw value in microseconds.
    public var microseconds: Duration {
        .microseconds(rawValue)
    }

    /// The tempo, in crotchets a minute, at which a note lasts as long as its raw value says.
    public static let standardTempo: Double = 60

    /// How long a note lasts at the tempo, in crotchets a minute. At the standard tempo of 60, a
    /// crotchet lasts a second.
    public func duration(atTempo tempo: Double) -> Duration {
        tempo == Self.standardTempo ? duration : duration * (Self.standardTempo / tempo)
    }
}

extension NoteDuration: CaseIterable {
    /// Any duration, chosen with the system's random number generator.
    public static var randomDuration: NoteDuration {
        Self.allCases.randomElement()!
    }
}

extension NoteDuration: Comparable {
    public static func < (lhs: NoteDuration, rhs: NoteDuration) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
}

extension NoteDuration: Codable {
	
}

extension NoteDuration: CustomStringConvertible {
	public var description: String {
		switch self {
		case .breve:
			return "Breve"
		case .semibreve:
			return "Semibreve"
		case .dottedMinim:
			return "Dotted Minim"
		case .minim:
			return "Minim"
		case .dottedCrotchet:
			return "Dotted Crotchet"
		case .crotchet:
			return "Crotchet"
		case .quaver:
			return "Quaver"
		}
	}
}
