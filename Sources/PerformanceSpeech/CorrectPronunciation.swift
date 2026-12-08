//
//  CorrectPronunciation.swift
//  PerformanceKit
//
//  Created by Michael Scott on 24/12/2023.
//

import Foundation

/// An IPA string specifying a correct pronunciation.
///
/// The pronunciation covers a range of a part's string, given as an `NSRange` would be, in UTF-16
/// code units. Every word the range touches is spoken with the IPA.
public struct CorrectPronunciation: Codable, Equatable, Sendable {
	/// The pronunciation, in the International Phonetic Alphabet.
	public let ipa: String
	/// Where the range starts in the part's string, in UTF-16 code units.
	public let location: Int
	/// The length of the range, in UTF-16 code units.
	public let length: Int
}
