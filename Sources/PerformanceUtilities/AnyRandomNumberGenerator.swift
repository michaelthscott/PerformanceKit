//
//  AnyRandomNumberGenerator.swift
//  PerformanceKit
//
//  Created by Michael Scott on 10/11/2026.
//

/// A random number generator of any kind, as a concrete type that can be passed `inout` to
/// functions generic over their generator.
public struct AnyRandomNumberGenerator: RandomNumberGenerator {
    private var base: any RandomNumberGenerator

    /// A generator that gives the base generator's numbers.
    public init(_ base: any RandomNumberGenerator) {
        self.base = base
    }

    public mutating func next() -> UInt64 {
        base.next()
    }
}
