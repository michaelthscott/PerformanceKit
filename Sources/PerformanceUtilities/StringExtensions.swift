//
//  StringExtensions.swift
//  PerformanceKit
//
//  Created by Michael Scott on 20/01/2024.
//

import Foundation

extension String {
	/// The words, separated by runs of whitespace or newlines. Punctuation stays attached to its word.
	public var words: [String] {
		split(whereSeparator: \.isWhitespace).map(String.init)
	}
	
	/// The number of words.
	public var wordCount: Int {
		words.count
	}

	// FIXME: This is just a rough estimate.
	/// Roughly how long the words take to say, at 183 words a minute.
	///
	/// For a part shaped for recitation, `Declamation.expectedDuration` is closer, as it counts the pauses and the rate.
	public var speakingTime: Duration {
		// 183 words per minute
		.seconds(Double(wordCount) / 3.05)
	}
}
