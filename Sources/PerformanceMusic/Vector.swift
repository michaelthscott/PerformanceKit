//
//  Vector.swift
//  PerformanceKit
//
//  Created by Michael Scott on 16/12/2023.
//

import Foundation
import PerformanceUtilities

public typealias NoteDurationVector = Vector<NoteDuration>
public typealias NoteIntervalVector = Vector<NoteInterval>
public typealias NoteDurationVectors = WeightedSet<NoteDurationVector>
public typealias NoteIntervalVectors = WeightedSet<NoteIntervalVector>

/// A pattern of consecutive intervals or durations taken from a tune, weighted by how often it occurs.
///
/// A vector's identity is its elements alone, so a `WeightedSet` of vectors finds a pattern whatever
/// its weight, and adds up the weights of the times it occurs.
public struct Vector<Element: Codable & Equatable & Comparable & Hashable>: Weighted {
	/// The pattern, in the order it occurs.
	public let elements: [Element]
	/// How often the pattern occurs, which makes it more likely to be chosen.
	public var weight: Int

	/// A pattern of the elements, with the weight.
	public init(_ elements: [Element], weight: Int = 0) {
		self.elements = elements
		self.weight = weight
	}
}

extension Vector: Comparable {
    /// Shorter vectors come first; vectors of the same length are compared element by element.
    /// Weights are ignored, as they are in equality.
    public static func < (lhs: Vector<Element>, rhs: Vector<Element>) -> Bool {
		guard lhs.elements.count == rhs.elements.count else {
			return lhs.elements.count < rhs.elements.count
		}
		return lhs.elements.lexicographicallyPrecedes(rhs.elements)
    }
    
    public static func == (lhs: Vector<Element>, rhs: Vector<Element>) -> Bool {
        lhs.elements == rhs.elements
    }
}

extension Vector: Sendable where Element: Sendable {}

extension Vector: Hashable {
	/// Hashes the elements alone, so that vectors which are equal, whatever their weights, hash the same.
	public func hash(into hasher: inout Hasher) {
		hasher.combine(elements)
	}
}

extension Vector: Codable {
    public enum CodingKeys: String, CodingKey {
        case elements, weight
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(elements, forKey: .elements)
        try container.encode(weight, forKey: .weight)
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let elements = try container.decode([Element].self, forKey: .elements)
        let weight = try container.decode(Int.self, forKey: .weight)
		self.init(elements)
		self.weight = weight
    }
}

// MARK: - ExpressibleByArrayLiteral
extension Vector: ExpressibleByArrayLiteral {
	public typealias ArrayLiteralElement = Element
	
	public init(arrayLiteral elements: ArrayLiteralElement...) {
		self.init(elements)
	}
}

// MARK: - Sequence
extension Vector: Sequence {
	public var isEmpty: Bool {
		elements.isEmpty
	}
	
	public var count: Int {
		elements.count
	}
	
	public func makeIterator() -> Array<Element>.Iterator {
		elements.makeIterator()
	}
}

// MARK: - Collection
extension Vector: Collection {
	public var startIndex: Int {
		elements.startIndex
	}
	
	public var endIndex: Int {
		elements.endIndex
	}
	
	// We use this in Composer.compose() to access the intervals and durations.
	
	public subscript(index: Int) -> Element {
		elements[index]
	}
	public func index(after i: Array<Element>.Index) -> Array<Element>.Index {
		elements.index(after: i)
	}
}

// MARK: - CustomStringConvertible
extension Vector: CustomStringConvertible {
	public var description: String {
		"Vector(\(elements)], weight: \(weight))"
	}
}

