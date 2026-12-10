//
//  ScoreTests.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 01/11/2026.
//

import Foundation
import Testing
@testable import PerformanceMusic
import PerformanceUtilities
import PerformanceTestSupport

struct ScoreTests {

    /// A score file with every kind of item a score can have reads as written.
    @Test func testReadMarkdownFixture() throws {
        let url = try #require(Bundle.module.url(forResource: "TestScore", withExtension: "md"))
        let slow = NoteSelection(patterns: NoteSelection.standard.patterns, tempo: 40)
        let score = try Score(markdown: String(contentsOf: url, encoding: .utf8), notes: .standard, selections: ["Slow": slow])
        let flute = Instrument(program: .flute)
        let expected = Score(title: "Test Score", sections: [
            ScoreSection(name: "Ballad", sections: [
                ScoreSection(name: "Title", rest: 2.5),
                ScoreSection(name: "Introduction", tracks: [
                    Track(instruments: [.violin], notes: .standard, stretches: [Stretch(start: .seconds(2), end: .seconds(11))]),
                    Track(instruments: [.cello], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .seconds(13), volume: 0.5)]),
                ], rest: 15),
            ]),
            ScoreSection(name: "Stanza", sections: [
                ScoreSection(name: "First line", tracks: [
                    Track(instruments: [.violin, .cello], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .seconds(1))]),
                    Track(instruments: [.viola], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .seconds(1)),
                                                                               Stretch(start: .seconds(1), end: .afterRecitation(seconds: 1), volume: 0.9)]),
                ], recitationStart: 1),
                ScoreSection(name: "Later line", tracks: [
                    Track(instruments: [.violin], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .seconds(3))]),
                    Track(instruments: [flute], notes: slow, stretches: [Stretch(start: .seconds(1), end: .seconds(2), volume: 0),
                                                                        Stretch(start: .seconds(3), end: .endOfRecitation),
                                                                        Stretch(start: .afterRecitation(seconds: 0.5), end: .afterRecitation(seconds: 2))]),
                ], recitationStart: 3, sections: [
                    ScoreSection(name: "Later parts", tracks: [
                        Track(instruments: [.viola], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .endOfRecitation, volume: 0.9)], continues: true),
                    ], recitationStart: 0.25),
                ]),
            ]),
        ])
        #expect(score == expected)
        #expect(try score.intermission("Ballad", "Title") == Intermission(seconds: 2.5))
        #expect(try score.intermission("Ballad", "Introduction").seconds == 15)
        #expect(try score.interlude("Stanza", "Later line", "Later parts").tracks.first?.continues == true)
        #expect(score.noteSelections == [.standard, slow])
        #expect(score.instruments == [.violin, .viola, .cello, flute])
    }

    /// An intermission lasts until its last stretch ends, or longer if it's given a length.
    @Test func testIntermissionLength() {
        let tracks = [Track(instruments: [.viola], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .seconds(5))])]
        #expect(Intermission(tracks: tracks).seconds == 5)
        #expect(Intermission(tracks: tracks, seconds: 7).seconds == 7)
        #expect(Intermission(tracks: tracks, seconds: 3).seconds == 5)
        #expect(Intermission().seconds == 0)
    }

    @Test func testMissingScore() {
        #expect(throws: AssetError.self) {
            try Score.asset(named: "NoSuchScore", notes: .standard)
        }
    }

    /// A moment from the end of the recitation is expected once the recitation is expected to finish.
    @Test func testExpectedMoment() {
        #expect(Moment.seconds(2).expected(recitationEnd: .seconds(10)) == .seconds(2))
        #expect(Moment.afterRecitation(seconds: 1).expected(recitationEnd: .seconds(10)) == .seconds(11))
    }

    /// Only a time from the start is certainly before a time from the end, whatever the recitation's length.
    @Test func testMomentOrder() {
        #expect(Moment.seconds(1).isBefore(.seconds(2)))
        #expect(!Moment.seconds(2).isBefore(.seconds(2)))
        #expect(Moment.seconds(100).isBefore(.endOfRecitation))
        #expect(Moment.endOfRecitation.isBefore(.afterRecitation(seconds: 1)))
        #expect(!Moment.endOfRecitation.isBefore(.seconds(100)))
    }

    /// Stretches are described as they're written in a score.
    @Test func testStretchDescription() {
        #expect(Stretch(start: .seconds(0), end: .seconds(5.5)).description == "0s–5.5s")
        #expect(Stretch(start: .seconds(5), end: .afterRecitation(seconds: 1), volume: 0.6).description == "5s–end+1s at 60%")
        #expect(Stretch(start: .seconds(5), end: .endOfRecitation).description == "5s–end")
    }

    /// Every instrument has its own name, so each can be written in the score.
    @Test func testInstrumentNamesAreDistinct() {
        let names = Score.programInstruments.map(\.name)
        #expect(Set(names).count == names.count)
    }

    /// A score with the standard selection in one section and another in a section under it.
    private var nestedScore: Score {
        let intersection = NoteSelection(patterns: NoteSelection.standard.patterns, operations: [.intersection])
        let stretch = Stretch(start: .seconds(0), end: .seconds(1))
        return Score(title: "Nested", sections: [
            ScoreSection(name: "Outer", tracks: [Track(instruments: [.violin, .viola], notes: .standard, stretches: [stretch])], sections: [
                ScoreSection(name: "Inner", tracks: [Track(instruments: [.cello], notes: intersection, stretches: [stretch])], recitationStart: 1),
            ]),
        ])
    }

    /// Every selection and instrument of every section is found, however deep.
    @Test func testNoteSelectionsAndInstruments() {
        let intersection = NoteSelection(patterns: NoteSelection.standard.patterns, operations: [.intersection])
        #expect(nestedScore.noteSelections == [.standard, intersection])
        #expect(nestedScore.instruments == [.violin, .viola, .cello])
    }

    /// Sections are found by their path, and played as interludes or intermissions as they're recited or not.
    @Test func testLooksUpSectionsByPath() throws {
        let score = nestedScore
        #expect(score["Outer"]?.name == "Outer")
        #expect(score["Outer", "Inner"]?.name == "Inner")
        #expect(score["Outer"]?["Inner"]?.isRecited == true)
        #expect(score["Inner"] == nil)
        #expect(try score.intermission("Outer").seconds == 1)
        #expect(try score.interlude("Outer", "Inner").recitationStart == 1)
        #expect(throws: ScoreError.self) { try score.interlude("Outer") }
        #expect(throws: ScoreError.self) { try score.intermission("Outer", "Inner") }
        #expect(throws: ScoreError.self) { try score.intermission("Missing") }
    }

    // MARK: - Markdown

    /// A score in Markdown, with the later parts' cues given, each intermission a second's rest, and
    /// each other line simply recited.
    func markdown(laterPart cues: [String] = ["- Recite: 0s"]) -> String {
        """
        # Test

        ## Ballad

        ### Introduction

        - Rest: 0s–1s

        ## Canto

        ### Intermission

        - Rest: 0s–1s

        ## Stanza

        ### First line

        - Recite: 0s

        ### Later line

        - Recite: 0s

        ### Intermission

        - Rest: 0s–1s

        ## Line

        ### Later parts

        \(cues.joined(separator: "\n"))
        """
    }

    func score(_ markdown: String) throws -> Score {
        try Score(markdown: markdown, notes: .standard)
    }

    @Test func testReadMarkdown() throws {
        let score = try score(markdown())
        #expect(score.title == "Test")
        #expect(score.sections.map(\.name) == ["Ballad", "Canto", "Stanza", "Line"])
        #expect(score["Stanza"]?.sections.map(\.name) == ["First line", "Later line", "Intermission"])
        for path in [["Ballad", "Introduction"], ["Canto", "Intermission"], ["Stanza", "Intermission"]] {
            #expect(score[path]?.intermission == Intermission(seconds: 1))
        }
        for path in [["Stanza", "First line"], ["Stanza", "Later line"], ["Line", "Later parts"]] {
            #expect(score[path]?.interlude == Interlude())
        }
    }

    /// A description, written as a quote, is skipped wherever it goes, so the score reads the same.
    @Test func testReadMarkdownDescriptions() throws {
        let described = markdown()
            .replacingOccurrences(of: "# Test\n", with: "> A score for testing.\n# Test\n>\n")
            .replacingOccurrences(of: "## Canto\n", with: "## Canto\n\n> After each canto.\n")
            .replacingOccurrences(of: "### Introduction\n", with: "### Introduction\n\n>Before the ballad.\n")
            .replacingOccurrences(of: "- Recite: 0s\n", with: "- Recite: 0s\n  > Straight away.\n")
        #expect(try score(described) == score(markdown()))
    }

    /// Sections can go as deep as there are heading levels, and a list can follow any heading.
    @Test func testReadMarkdownNestedSections() throws {
        let score = try score("""
            # Diary

            ## Day

            - Rest: 0s–2s

            ### Entry

            - Recite: 1s

            #### First part

            - Violin: 0s–end
            - Recite: 2s
            """)
        #expect(try score.intermission("Day").seconds == 2)
        #expect(try score.interlude("Day", "Entry").recitationStart == 1)
        #expect(try score.interlude("Day", "Entry", "First part").tracks.map(\.instruments) == [[.violin]])
    }

    /// Each instrument line gives its instruments' stretches, and Recite says when the part starts,
    /// wherever it's written in the list.
    @Test func testReadMarkdownCues() throws {
        let score = try score(markdown(laterPart: ["- Violin, Cello: 0s–5s",
                                                   "- Recite: 5.5s",
                                                   "- Viola: 0s-5s, 5s–end+1s at 60%",
                                                   "- Flute: 1s–2s at 0%, 3s–end, end+0.5s–end+2s"]))
        let expected = Interlude(recitationStart: 5.5, tracks: [
            Track(instruments: [.violin, .cello], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .seconds(5))]),
            Track(instruments: [.viola], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .seconds(5)),
                                                                       Stretch(start: .seconds(5), end: .afterRecitation(seconds: 1), volume: 0.6)]),
            Track(instruments: [Instrument(program: .flute)], notes: .standard, stretches: [Stretch(start: .seconds(1), end: .seconds(2), volume: 0),
                                                                                            Stretch(start: .seconds(3), end: .endOfRecitation),
                                                                                            Stretch(start: .afterRecitation(seconds: 0.5), end: .afterRecitation(seconds: 2))]),
        ])
        #expect(try score.interlude("Line", "Later parts") == expected)
    }

    /// The score names the instruments it's given, such as two violins of the same program.
    @Test func testReadMarkdownWithTheGivenInstruments() throws {
        let first = Instrument(name: "Violin I", program: .violin, range: .g2 ... .a6)
        let second = Instrument(name: "Violin II", program: .violin, range: .g2 ... .a6)
        let score = try Score(markdown: markdown(laterPart: ["- Violin I, Violin II: 0s–1s", "- Recite: 0s"]), instruments: [first, second], notes: .standard)
        let tracks = try score.interlude("Line", "Later parts").tracks
        #expect(tracks.first?.instruments.map(\.name) == ["Violin I", "Violin II"])
        #expect(tracks.first?.instruments.map(\.program) == [.violin, .violin])
        #expect(throws: ScoreError.self) {
            try Score(markdown: markdown(laterPart: ["- Violin: 0s–1s", "- Recite: 0s"]), instruments: [first, second], notes: .standard)
        }
    }

    /// A `Notes` item selects the notes of the tracks after it in its section, and no further.
    @Test func testReadMarkdownNotes() throws {
        let slow = NoteSelection(patterns: NoteSelection.standard.patterns, tempo: 40)
        let score = try Score(markdown: markdown(laterPart: ["- Violin: 0s–1s", "- Notes: Slow", "- Viola: 0s–1s", "- Recite: 0s"]),
                              notes: .standard, selections: ["Slow": slow])
        #expect(try score.interlude("Line", "Later parts").tracks.map(\.notes) == [.standard, slow])
        #expect(try score.interlude("Stanza", "Later line").tracks.isEmpty)
        #expect(throws: ScoreError.self) {
            try Score(markdown: markdown(laterPart: ["- Notes: Fast", "- Recite: 0s"]), notes: .standard, selections: ["Slow": slow])
        }
    }

    /// Mistakes in a section's cues, each with the line it's on.
    static let mistakes: [([String], Int)] = [
        (["- Kazoo: 0s–1s", "- Recite: 0s"], 33),                  // No such instrument.
        (["- Viola: 0s–1s at 120%", "- Recite: 0s"], 33),          // Too loud.
        (["- Viola: 0s–1", "- Recite: 0s"], 33),                   // A time without seconds.
        (["- Viola: 0s", "- Recite: 0s"], 33),                     // A time rather than a stretch.
        (["- Viola: 2s–1s", "- Recite: 0s"], 33),                  // A stretch that ends before it starts.
        (["- Viola: 1s–1s", "- Recite: 0s"], 33),                  // A stretch that ends as it starts.
        (["- Viola: 0s–2s, 1s–3s", "- Recite: 0s"], 33),           // Overlapping stretches.
        (["- Viola: end–end+1s, 1s–2s", "- Recite: 0s"], 33),      // A time from the start after the end.
        (["- Viola: end–2s", "- Recite: 0s"], 33),                 // A stretch from the end to a time from the start.
        (["- Viola: 0s–1s", "- Viola, Cello: 2s–3s", "- Recite: 0s"], 34), // An instrument named twice.
        (["- Viola 0s–1s", "- Recite: 0s"], 33),                   // No colon.
        (["- Kazoo continues: 0s–1s", "- Recite: 0s"], 33),        // No such instrument to continue.
        (["- Recite: end"], 33),                                   // Recited from the end of the recitation.
        (["- Recite: 0s", "- Recite: 1s"], 34),                    // Recited twice.
        (["- Rest: 0s–1s", "- Recite: 0s"], 33),                   // A rest where something is recited.
        (["Recite: 0s"], 33),                                      // Not a list item.
        (["- Viola: 0s–end"], 33),                                 // A time from the end where nothing is recited.
        (["- Viola continues: 0s–1s"], 33),                        // A melody carried on where nothing is recited.
        (["- Recite: 0s", "### Later parts"], 34),                 // A section twice.
        (["- Recite: 0s", "## Stanza"], 34),                       // A top-level section twice.
        (["- Recite: 0s", "#### Deeper", "###### Too deep"], 35),  // A section two levels below the one before.
    ]

    @Test(arguments: mistakes)
    func testMarkdownMistakes(cues: [String], line: Int) {
        let error = #expect(throws: ScoreError.self) { try score(markdown(laterPart: cues)) }
        #expect(error?.line == line, "\(String(describing: error))")
    }

    /// An intermission's instruments and rests, which together give its length.
    @Test func testReadMarkdownIntermission() throws {
        let markdown = markdown().replacingOccurrences(of: "## Canto\n\n### Intermission\n\n- Rest: 0s–1s",
                                                       with: "## Canto\n\n### Intermission\n\n- Violin: 2s–11s\n- Cello: 0s–13s at 50%\n- Rest: 13s–15s")
        let score = try score(markdown)
        let expected = Intermission(tracks: [Track(instruments: [.violin], notes: .standard, stretches: [Stretch(start: .seconds(2), end: .seconds(11))]),
                                             Track(instruments: [.cello], notes: .standard, stretches: [Stretch(start: .seconds(0), end: .seconds(13), volume: 0.5)])],
                                    seconds: 15)
        #expect(try score.intermission("Canto", "Intermission") == expected)
    }

    /// A section that only rests, such as a title, rests until its last rest ends.
    @Test func testReadMarkdownTitleRest() throws {
        #expect(try score(markdown())["Canto", "Title"] == nil)
        let markdown = markdown().replacingOccurrences(of: "## Canto\n\n",
                                                       with: "## Canto\n\n### Title\n\n- Rest: 0s–2s, 2s–2.5s\n\n")
        #expect(try score(markdown).intermission("Canto", "Title") == Intermission(seconds: 2.5))
    }

    /// An instrument written with `continues` carries on its melody from the part before.
    @Test func testReadMarkdownContinues() throws {
        let score = try score(markdown(laterPart: ["- Viola continues: 0s–end at 90%", "- Recite: 0.25s"]))
        let expected = Interlude(recitationStart: 0.25,
                                 tracks: [Track(instruments: [.viola],
                                                notes: .standard,
                                                stretches: [Stretch(start: .seconds(0), end: .endOfRecitation, volume: 0.9)],
                                                continues: true)])
        #expect(try score.interlude("Line", "Later parts") == expected)
    }

    /// Mistakes in an intermission, which has nothing recited in it, each on line 13.
    @Test(arguments: ["- Viola: 0s–end",           // A time from the end of a recitation.
                      "- Rest: 0s–end+1s",         // A rest until after a recitation.
                      "- Rest: 0s–1s at 50%",      // A rest with a volume.
                      "- Viola continues: 0s–1s"]) // A melody carried on into an intermission.
    func testMarkdownIntermissionMistakes(cue: String) {
        let markdown = markdown().replacingOccurrences(of: "## Canto\n\n### Intermission\n\n- Rest: 0s–1s",
                                                       with: "## Canto\n\n### Intermission\n\n\(cue)")
        let error = #expect(throws: ScoreError.self) { try score(markdown) }
        #expect(error?.line == 13, "\(String(describing: error))")
    }

    /// Mistakes in the score as a whole.
    @Test func testMarkdownScoreMistakes() {
        let mistakes = [
            markdown().replacingOccurrences(of: "## Ballad\n\n", with: ""),                     // A section under no section.
            markdown().replacingOccurrences(of: "# Test\n\n", with: ""),                        // No title.
            markdown().replacingOccurrences(of: "# Test\n\n", with: "# Test\n\n# Again\n\n"),   // Two titles.
            markdown().replacingOccurrences(of: "# Test\n\n", with: "# Test\n\n- Rest: 0s–1s\n\n"), // A list before any section.
        ]
        for mistake in mistakes {
            #expect(throws: ScoreError.self) { try score(mistake) }
        }
    }
}
