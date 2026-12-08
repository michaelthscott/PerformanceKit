//
//  ArraySliceSequence.swift
//  PerformanceKit
//
//  Created by Michael Scott on 05/12/2023.
//

/// A sequence of the overlapping slices of an array of a given width, moving one element at a time.
///
/// `[1, 2, 3, 4].slices(width: 2)` gives `[1, 2]`, `[2, 3]` and `[3, 4]`. A tune's patterns of
/// intervals and durations are taken from slices such as these.
public struct ArraySliceSequence<Element>: Sequence {
    private let elements: ArraySlice<Element>
    /// The number of elements in each slice.
    public let width: Int

    /// The slices of the array of the width.
    public init(_ elements: Array<Element>, width: UInt) {
        self.init(elements[...], width: width)
    }

    /// The slices of the array slice of the width. Each slice keeps the indices of the elements it holds.
    public init(_ elements: ArraySlice<Element>, width: UInt) {
        self.elements = elements
        self.width = Int(width)
    }

    /// Whether there are no slices, as when the width is zero or wider than the elements.
    public var isEmpty: Bool {
        return count == 0
    }

    /// The number of slices: one for each element that a whole slice can start at.
    public var count: Int {
        guard width > 0, elements.count >= width else {
            return 0
        }
        return elements.count - (width - 1)
    }

    public func makeIterator() -> AnyIterator<ArraySlice<Element>> {
        var sliceStart = elements.startIndex
        return AnyIterator {
            guard sliceStart < self.elements.endIndex else {
                return nil
            }
            let sliceEnd = self.elements.index(sliceStart, offsetBy: self.width)
            guard sliceEnd <= self.elements.endIndex else {
                return nil
            }
            defer {
                self.elements.formIndex(after: &sliceStart)
            }
            return self.elements[sliceStart..<sliceEnd]
        }
    }
}

extension Array {
    /// The overlapping slices of the array of the width, moving one element at a time.
    public func slices(width: UInt) -> ArraySliceSequence<Element> {
		ArraySliceSequence<Element>(self[..<endIndex], width: width)
    }
}

extension ArraySlice {
    /// The overlapping slices of the array slice of the width, moving one element at a time.
    public func slices(width: UInt) -> ArraySliceSequence<Element> {
        ArraySliceSequence<Element>(self, width: width)
    }
}
