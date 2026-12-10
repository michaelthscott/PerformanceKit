//
//  WeightedSet.swift
//  PerformanceKit
//
//  Created by Michael Scott on 12/12/2023.
//

import Foundation
import SwiftUI

/// The set finds elements by `==` and keeps them in order by `<`, neither of which looks at the weight.
public typealias WeightedSetElement = Weighted & Comparable

/// A set whose elements each carry a weight, such as how often they occur, from which an element
/// can be chosen at random in proportion to its weight.
///
/// Adding an element that the set already holds adds to its weight rather than replacing it. The set
/// operations follow `SetAlgebra`'s names, but combine weights, so the set doesn't conform to it.
public struct WeightedSet<Element: WeightedSetElement>: RandomAccessCollection {
    /// The elements, each with its weight, including any slots whose weight has fallen to zero.
    public private(set) var elements: [Element]
	
	/// The empty set.
    init() {
		elements = []
    }
	
	/// Initialise the set with the specified elements.
	/// Note that weights will be summed for identical elements.
	/// - Parameter elements: Initial elements for the set.
	public init(_ elements: [Element]) {
		self.init()
		for element in elements {
			addWeight(element.weight, to: element)
		}
		self.elements.sort()
	}
	
	/// The elements which have a non-zero weight.
    public var weightedElements: [Element] {
        elements.filter { $0.weight > 0 }
    }

	/// Selects an element at random, with a probability proportional to its weight.
	///
	/// Elements with a weight of zero or less are never selected.
	/// - Parameter generator: The random number generator to use.
	/// - Returns: The element, or `nil` if no element has a positive weight.
	public func weightedRandomElement<T: RandomNumberGenerator>(using generator: inout T) -> Element? {
		let candidates = weightedElements
		let totalWeight = candidates.reduce(0) { $0 + $1.weight }
		guard totalWeight > 0 else { return nil }
		// Pick a point in the total weight, then find the element whose share of the total contains it.
		var remaining = Int.random(in: 0..<totalWeight, using: &generator)
		for candidate in candidates {
			if remaining < candidate.weight {
				return candidate
			}
			remaining -= candidate.weight
		}
		return nil
	}

	/// Selects an element at random, with a probability proportional to its weight.
	///
	/// Elements with a weight of zero or less are never selected.
	/// - Returns: The element, or `nil` if no element has a positive weight.
	public func weightedRandomElement() -> Element? {
		var generator = SystemRandomNumberGenerator()
		return weightedRandomElement(using: &generator)
	}
	
	/// Whether the set has no element with a positive weight, matching `contains(_:)`.
	///
	/// Zero-weight slots don't count, so a set can be empty while `count` is not zero.
    public var isEmpty: Bool {
        !elements.contains { $0.weight > 0 }
    }
    
    /// The start index.
    public var startIndex: Int {
        elements.startIndex
    }
    
    /// The end index.
    public var endIndex: Int {
        elements.endIndex
    }
    
    /// The weight of an element. This doesn't change the set.
    /// - Parameter element: The element.
    /// - Returns: The associated weight, or zero if the set doesn't hold the element.
	public func weight(of element: Element) -> Int {
        elements.firstIndex(of: element).map { elements[$0].weight } ?? 0
    }

    /// The index of an element, adding a zero-weight slot for it at the end if the set doesn't hold it.
    /// To look an element up without changing the set, use `firstIndex(of:)`, `weight(of:)` or `contains(_:)`.
    private mutating func slot(for element: Element) -> Int {
        if let index = elements.firstIndex(of: element) {
            return index
        }
		var copy = element
		copy.weight = 0
		elements.append(copy)
		return elements.endIndex - 1
    }

    /// Sets the weight of an element, adding the element to the end of the set if it doesn't hold it.
    /// - Parameters:
    ///   - weight: The new weight.
    ///   - element: The element. Its own weight is ignored.
    public mutating func setWeight(_ weight: Int, of element: Element) {
        elements[slot(for: element)].weight = weight
    }

    /// Adds to the weight of an element, adding the element to the end of the set if it doesn't hold it.
    /// - Parameters:
    ///   - weight: The weight to add.
    ///   - element: The element. Its own weight is ignored.
    public mutating func addWeight(_ weight: Int, to element: Element) {
        elements[slot(for: element)].weight += weight
    }

    // The set isn't a MutableCollection: these rearrange the elements without being able to create duplicates.

    /// Moves the elements at the specified offsets to the specified destination offset.
    public mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        elements.move(fromOffsets: source, toOffset: destination)
    }

    /// Reverses the order of the elements.
    public mutating func reverse() {
        elements.reverse()
    }

    /// Shuffles the elements.
    public mutating func shuffle() {
        elements.shuffle()
    }

    /// Shuffles the elements, using the specified random number generator.
    public mutating func shuffle<T: RandomNumberGenerator>(using generator: inout T) {
        elements.shuffle(using: &generator)
    }

    /// Sorts the elements with the specified ordering.
    public mutating func sort(by areInIncreasingOrder: (Element, Element) -> Bool) {
        elements.sort(by: areInIncreasingOrder)
    }

    /// The element at the specified position.
    public subscript(position: Int) -> Element {
        elements[position]
    }

	/// The elements in the specified range.
	public subscript(bounds: Range<Int>) -> ArraySlice<Element> {
		elements[bounds]
	}
}

// MARK: - Equatable
extension WeightedSet: Equatable {
    /// Two sets are equal when they hold the same elements with the same weights.
    /// The order of the elements and any zero-weight slots are ignored.
    public static func == (lhs: WeightedSet, rhs: WeightedSet) -> Bool {
        let lhsElements = lhs.weightedElements.sorted()
        let rhsElements = rhs.weightedElements.sorted()
        return lhsElements.count == rhsElements.count
            && zip(lhsElements, rhsElements).allSatisfy { $0 == $1 && $0.weight == $1.weight }
    }
}

// MARK: - Hashable
extension WeightedSet: Hashable where Element: Hashable {
    /// Hashes each weighted element with its weight, in order, to match `==`.
    public func hash(into hasher: inout Hasher) {
        for element in weightedElements.sorted() {
            hasher.combine(element)
            hasher.combine(element.weight)
        }
    }
}

// MARK: - Sendable
extension WeightedSet: Sendable where Element: Sendable {}

// MARK: - Codable
extension WeightedSet: Codable where Element: Codable {
    /// Encodes the weighted elements, each with its weight, in order. Zero-weight slots are left out.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(weightedElements)
    }

    /// Decodes the elements, summing the weights of identical elements and sorting them, as `init(_:)` does.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(try container.decode([Element].self))
    }
}

// MARK: - Set operations

// These follow SetAlgebra's names, but the set doesn't conform to it: adding weights breaks its laws,
// so that, for example, x.union(x) doubles every weight rather than equalling x.
extension WeightedSet {
	/// Whether the set holds the element with a positive weight.
	public func contains(_ element: Element) -> Bool {
        weight(of: element) > 0
    }

	/// The elements of either set, the weights of any in both added together.
	public func union(_ other: WeightedSet) -> WeightedSet {
        var union = WeightedSet(elements)
        for element in other.elements {
			union.addWeight(element.weight, to: element)
        }
        return union
    }

	/// The elements in both sets, with their weights in the two added together.
	public func intersection(_ other: WeightedSet) -> WeightedSet {
        var intersection = WeightedSet()
        for element in other.elements {
            if contains(element) && other.contains(element) {
				let weight = weight(of: element) + other.weight(of: element)
                intersection.setWeight(weight, of: element)
            }
        }
        return intersection
    }

    /// The elements in one set but not the other, each with its weight in the set that holds it.
    public func symmetricDifference(_ other: WeightedSet) -> WeightedSet {
        var symmetricDifference = WeightedSet()
        for element in elements {
            if !other.contains(element) {
                symmetricDifference.setWeight(element.weight, of: element)
            }
        }
        for element in other.elements {
            if !contains(element) {
                symmetricDifference.setWeight(element.weight, of: element)
            }
        }
        return symmetricDifference
    }
    
    /// Adds the new member's weight to the element's weight.
    /// - Parameter newMember: The element, with the weight to add.
    /// - Returns: Whether the set didn't contain the element before but does now, and the element as it is after the insertion.
    @discardableResult
    public mutating func insert(_ newMember: Element) -> (inserted: Bool, memberAfterInsert: Element) {
        let alreadyContains = contains(newMember)
        let index = slot(for: newMember)
        elements[index].weight += newMember.weight
        return (!alreadyContains && contains(newMember), elements[index])
    }

    /// Takes the member's weight away from the element's weight, stopping at zero.
    /// A member with no positive weight, such as `Element(rawValue:)`, takes away all of the element's weight.
    /// - Parameter member: The element, with the weight to take away.
    /// - Returns: The element as it was before the removal, or `nil` if the set didn't contain it.
    @discardableResult
    public mutating func remove(_ member: Element) -> Element? {
        guard let index = elements.firstIndex(of: member), elements[index].weight > 0 else { return nil }
        let removed = elements[index]
        let reduction = member.weight > 0 ? member.weight : removed.weight
        elements[index].weight = Swift.max(removed.weight - reduction, 0)
        return removed
    }

    /// Replaces the element's weight with the new member's weight.
    /// - Parameter newMember: The element, with its new weight.
    /// - Returns: The element as it was before the update, or `nil` if the set didn't contain it.
    @discardableResult
    public mutating func update(with newMember: Element) -> Element? {
        let previous = elements.firstIndex(of: newMember).map { elements[$0] }
        setWeight(newMember.weight, of: newMember)
        return previous.flatMap { $0.weight > 0 ? $0 : nil }
    }
    
	/// Replaces the set with its union with the other set.
	public mutating func formUnion(_ other: WeightedSet) {
		elements = union(other).elements
    }

	/// Replaces the set with its intersection with the other set.
	public mutating func formIntersection(_ other: WeightedSet) {
		elements = intersection(other).elements
    }

	/// Replaces the set with its symmetric difference with the other set.
	public mutating func formSymmetricDifference(_ other: WeightedSet) {
		elements = symmetricDifference(other).elements
    }

	/// Takes the other set's weights away from this set's, stopping at zero.
	public mutating func subtract(_ other: WeightedSet) {
		elements = subtracting(other).elements
    }

	/// The set with the other set's weights taken away, stopping at zero.
	public func subtracting(_ other: WeightedSet) -> WeightedSet {
        var copy = self
        for element in other.elements {
            guard let index = copy.elements.firstIndex(of: element) else { continue }
            copy.elements[index].weight = Swift.max(copy.elements[index].weight - element.weight, 0)
        }
        return copy
    }
    
    /// Whether the sets have no element in common with a positive weight in both.
	public func isDisjoint(with other: WeightedSet) -> Bool {
        for element in weightedElements {
            if other.contains(element) {
                return false
            }
        }
        return true
    }
    
    /// Whether every weighted element of this set has at least as much weight in the other set.
    public func isSubset(of other: WeightedSet) -> Bool {
        weightedElements.allSatisfy { other.weight(of: $0) >= $0.weight }
    }

    /// Whether every weighted element of the other set has at least as much weight in this set.
    public func isSuperset(of other: WeightedSet) -> Bool {
        other.isSubset(of: self)
    }

    /// Whether this set is a subset of the other set but isn't equal to it.
    public func isStrictSubset(of other: WeightedSet) -> Bool {
        isSubset(of: other) && self != other
    }

    /// Whether this set is a superset of the other set but isn't equal to it.
    public func isStrictSuperset(of other: WeightedSet) -> Bool {
        other.isStrictSubset(of: self)
    }

}

// MARK: - ExpressibleByArrayLiteral
extension WeightedSet: ExpressibleByArrayLiteral {
    public typealias ArrayLiteralElement = Element
	public init(arrayLiteral elements: ArrayLiteralElement...) {
        self.init(elements)
    }
}

// MARK: - CustomStringConvertible
extension WeightedSet: CustomStringConvertible {
    public var description: String {
        "WeightedSet(\(elements))"
    }
}

// MARK: - Element: SafeRawRepresentable
extension WeightedSet where Element: SafeRawRepresentable {
	/// The weight of the element with the raw value, or zero if the set doesn't hold it.
	public func weight(of rawValue: Element.RawValue) -> Int {
		weight(of: Element(rawValue: rawValue))
	}

	/// Whether the set holds the element with the raw value with a positive weight.
	public func contains(rawValue: Element.RawValue) -> Bool {
		contains(Element(rawValue: rawValue))
	}
}
