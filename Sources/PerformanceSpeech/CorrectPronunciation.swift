//
//  CorrectPronunciation.swift
//  PerformanceKit
//
//  Created by Michael Scott on 24/12/2023.
//

import Foundation

/// An IPA string specifying a correct pronunciation.
public struct CorrectPronunciation: Codable, Equatable, Sendable {
	public let ipa: String
	public let location: Int
	public let length: Int
}
