//
//  main.swift
//  PerformanceKit
//
//  Created by Michael Scott on 10/12/2026.
//

import Foundation
import PerformanceMusic
import PerformancePatterns

/// Turns tunes written in notation into the note patterns an app ships, and reports how well the
/// patterns hide the tunes. Nothing about the tunes but the patterns is written, and the report
/// names no tune, so it's safe to share.
let usage = """
    Usage: performance-patterns [options] <tune file>...

    Writes the note patterns PerformanceKit composes from, made from the tunes in the files.
    Each file holds one tune, written as notes such as "D3 quaver, F#2 dotted crotchet".

    Options:
      -o, --output <file>     Where to write the JSON. Without this, it's written to standard output.
      -w, --width <n>         The number of intervals or durations in each pattern. Default: 3.
      -m, --max-run <n>       The most notes of a tune that may be rebuilt for certain. Default: 2 × width + 1.
      --operations <list>     The set operations to keep, separated by commas, from union,
                              intersection and symmetricDifference. Default: all of them.
      -h, --help              Shows this help.

    """

/// Writes the message to standard error, out of the way of JSON written to standard output.
func report(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

/// Reports the mistake and stops.
func fail(_ message: String) -> Never {
    report("error: \(message)")
    exit(1)
}

var output: String?
var width: UInt = 3
var maximumRun: Int?
var operations = Composer.SetOperation.allCases
var files: [String] = []

var arguments = CommandLine.arguments.dropFirst()
/// The value after an option, such as the 4 in `--width 4`.
func value(after option: String, in arguments: inout ArraySlice<String>) -> String {
    guard let value = arguments.popFirst() else {
        fail("\(option) needs a value")
    }
    return value
}

while let argument = arguments.popFirst() {
    switch argument {
    case "-h", "--help":
        print(usage)
        exit(0)
    case "-o", "--output":
        output = value(after: argument, in: &arguments)
    case "-w", "--width":
        guard let number = UInt(value(after: argument, in: &arguments)) else { fail("\(argument) needs a whole number") }
        width = number
    case "-m", "--max-run":
        guard let number = Int(value(after: argument, in: &arguments)) else { fail("\(argument) needs a whole number") }
        maximumRun = number
    case "--operations":
        let names = value(after: argument, in: &arguments).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        operations = names.map { name in
            guard let operation = Composer.SetOperation(rawValue: name) else {
                fail("\"\(name)\" isn't an operation: use union, intersection or symmetricDifference")
            }
            return operation
        }
    default:
        if argument.hasPrefix("-") {
            fail("Unknown option \(argument)\n\n\(usage)")
        }
        files.append(argument)
    }
}

guard !files.isEmpty else {
    fail("No tune files\n\n\(usage)")
}

let tunes: [Tune] = files.map { path in
    let url = URL(fileURLWithPath: path)
    do {
        return try Tune(notation: String(contentsOf: url, encoding: .utf8), title: url.lastPathComponent)
    } catch let error as TuneNotationError {
        fail("\(url.lastPathComponent): \(error)")
    } catch {
        fail("Couldn't read \(path): \(error.localizedDescription)")
    }
}

let extractor = PatternExtractor(vectorWidth: width, maximumRun: maximumRun, operations: operations)
let extraction: PatternExtractor.Extraction
do {
    extraction = try extractor.extract(from: tunes)
} catch {
    fail("\(error)")
}

let summary = extraction.report
report("""
    Patterns \(width) wide from \(summary.tuneCount) tune\(summary.tuneCount == 1 ? "" : "s"), \
    allowing runs of up to \(summary.maximumRun) notes to be rebuilt.
      Intervals: longest run \(summary.intervals.longestRunBefore) → \(summary.intervals.longestRunAfter) notes, \
    \(summary.intervals.dropped) patterns dropped
      Durations: longest run \(summary.durations.longestRunBefore) → \(summary.durations.longestRunAfter) notes, \
    \(summary.durations.dropped) patterns dropped
    """)
if summary.tuneCount == 1 {
    report("warning: A single tune is hidden less well than one mixed with others. Consider adding more tunes.")
}
guard summary.isWithinLimit else {
    fail("""
        Some runs are still longer than \(summary.maximumRun) notes, as dropping more patterns would \
        leave nothing to compose from. Nothing was written. Try more tunes, a narrower width, or a \
        longer --max-run.
        """)
}

do {
    let json = try extraction.patterns.json()
    if let output {
        try json.write(to: URL(fileURLWithPath: output))
        report("Wrote \(output)")
    } else {
        FileHandle.standardOutput.write(json)
        FileHandle.standardOutput.write(Data("\n".utf8))
    }
} catch {
    fail("Couldn't write the patterns: \(error.localizedDescription)")
}
