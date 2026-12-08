//
//  SeededRandomNumberGenerator.swift
//  PerformanceKit
//
//  Created by Michael Scott on 10/11/2026.
//

/// A deterministic random number generator (SplitMix64) so that tests of random selection are repeatable.
public struct SeededRandomNumberGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    /// A generator that gives the same numbers every time it's made with the seed.
    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
