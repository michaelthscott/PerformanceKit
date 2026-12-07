//
//  VectorTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 16/12/2023.
//

import Testing
@testable import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

struct VectorTests {

    @Test func testComparable() {
        #expect(Vector<String>(["A"]) < Vector<String>(["A", "B"]))
        #expect(Vector<String>(["A", "B"]) == Vector<String>(["A", "B"]))
        #expect(Vector<String>(["A", "B"]) < Vector<String>(["A", "C"]))
        #expect(Vector<String>(["A", "B"]) < Vector<String>(["B", "C"]))
        #expect(Vector<String>(["A", "C"]) > Vector<String>(["A", "B"]))
        #expect(Vector<String>(["B", "C"]) > Vector<String>(["A", "B"]))
	}

    @Test func testComparableIsAStrictOrder() {
        let ab = Vector<Int>([1, 2])
        let ba = Vector<Int>([2, 1])
        // Each element is less in one position, but only the first differing position counts.
        #expect(ab < ba)
        #expect(!(ba < ab))
        #expect(!(ab < ab))
        #expect(!(ab < Vector<Int>([1, 2], weight: 5)))
    }

    @Test func testHashIgnoresWeight() {
        let light = Vector<Int>([1, 2], weight: 1)
        let heavy = Vector<Int>([1, 2], weight: 5)
        #expect(light == heavy)
        #expect(light.hashValue == heavy.hashValue)
        #expect(Set([light, heavy]).count == 1)
    }

    @Test func testWeightedSetEqualityIgnoresInsertionOrder() {
        let vectors = [Vector<Int>([1, 2], weight: 1), Vector<Int>([2, 1], weight: 1), Vector<Int>([1, 3], weight: 1)]
        let forwards = WeightedSet<Vector<Int>>(vectors)
        let backwards = WeightedSet<Vector<Int>>(vectors.reversed())
        #expect(forwards == backwards)
        #expect(forwards.hashValue == backwards.hashValue)
    }
	
    @Test func testSequence() {
		let empty: Vector<String> = []
		let notEmpty: Vector<String> = ["A"]
        #expect(empty.isEmpty)
        #expect(empty.count == 0)
        #expect(!notEmpty.isEmpty)
        #expect(notEmpty.count == 1)
		var iterator = notEmpty.makeIterator()
        #expect(iterator.next() == "A")
	}
	
    @Test func testCollection() {
		let empty: Vector<Int> = []
		let notEmpty: Vector<Int> = [1]
        #expect(empty.startIndex == empty.endIndex)
        #expect(notEmpty.startIndex == 0)
        #expect(notEmpty.endIndex == 1)
        #expect(notEmpty[0] == 1)
        #expect(notEmpty.index(after: 1) == 2)
	}
	
    @Test func testWeightedSet() {
		let set = WeightedSet<Vector<String>>([Vector<String>(["A", "B"], weight: 1), Vector<String>(["A", "B"], weight: 1), Vector<String>(["B", "C"], weight: 1)])
        #expect(set.count == 2)
        #expect(set[0] == Vector<String>(["A", "B"], weight: 1))
        #expect(set[1] == Vector<String>(["B", "C"], weight: 1))
	}

}
