//
//  SafeRawRepresentable.swift
//  PerformanceKit
//
//  Created by Michael Scott on 14/12/2023.
//

/// A type that can be made from any raw value, so that its initialiser never fails.
///
/// A `WeightedSet` of such elements can look an element up by its raw value alone.
public protocol SafeRawRepresentable: RawRepresentable {
    /// The value with the raw value.
    init(rawValue: Self.RawValue)
}
