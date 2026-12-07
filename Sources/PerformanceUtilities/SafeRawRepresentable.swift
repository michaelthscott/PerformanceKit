//
//  SafeRawRepresentable.swift
//  PerformanceKit
//
//  Created by Michael Scott on 14/12/2023.
//

public protocol SafeRawRepresentable: RawRepresentable {
    init(rawValue: Self.RawValue)
}
