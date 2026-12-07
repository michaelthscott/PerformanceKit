//
//  TestTunes.swift
//  PerformanceKitTests
//
//  Created by Michael Scott on 05/12/2023.
//

@testable import PerformanceMusic
import PerformanceUtilities

/// The tunes The Ballad of Connaught Square composes from, which the tests compose from too.
extension Tune {
    static let theSashMyFatherWore = Tune("The Sash My Father Wore",
										  [Note(value: .d3, duration: .quaver),
                                          Note(value: .c3, duration: .quaver),
                                          Note(value: .b2, duration: .crotchet),
                                          Note(value: .d2, duration: .crotchet),
                                          Note(value: .g2, duration: .crotchet),
                                          Note(value: .a2, duration: .crotchet),
                                          Note(value: .b2, duration: .dottedCrotchet),
                                          Note(value: .a2, duration: .quaver),
                                          Note(value: .g2, duration: .crotchet),
                                          Note(value: .b2, duration: .quaver),
                                          Note(value: .c3, duration: .quaver),
                                          Note(value: .d3, duration: .crotchet),
                                          Note(value: .d3, duration: .crotchet),
                                          Note(value: .c3, duration: .quaver),
                                          Note(value: .b2, duration: .quaver),
                                          Note(value: .c3, duration: .crotchet),
                                          Note(value: .a2, duration: .dottedMinim),
                                          Note(value: .a2, duration: .crotchet),
                                          Note(value: .a2, duration: .crotchet),
                                          Note(value: .fSharp2, duration: .crotchet),
                                          Note(value: .d2, duration: .crotchet),
                                          Note(value: .fSharp2, duration: .crotchet),
                                          Note(value: .a2, duration: .dottedCrotchet),
                                          Note(value: .b2, duration: .quaver),
                                          Note(value: .c3, duration: .quaver),
                                          Note(value: .b2, duration: .quaver),
                                          Note(value: .a2, duration: .quaver),
                                          Note(value: .d3, duration: .crotchet),
                                          Note(value: .d3, duration: .crotchet),
                                          Note(value: .c3, duration: .quaver),
                                          Note(value: .b2, duration: .quaver),
                                          Note(value: .a2, duration: .crotchet),
                                          Note(value: .g2, duration: .dottedMinim)])
    
    static let theBritishGrenadiers = Tune("The British Grenadiers",
										   [Note(value: .d2, duration: .crotchet),
                                           Note(value: .g2, duration: .crotchet),
                                           Note(value: .d2, duration: .crotchet),
                                           Note(value: .g2, duration: .crotchet),
                                           Note(value: .a2, duration: .crotchet),
                                           Note(value: .b2, duration: .minim),
                                           Note(value: .a2, duration: .crotchet),
                                           Note(value: .b2, duration: .quaver),
                                           Note(value: .c3, duration: .quaver),
                                           Note(value: .d3, duration: .crotchet),
                                           Note(value: .g2, duration: .crotchet),
                                           Note(value: .b2, duration: .quaver),
                                           Note(value: .a2, duration: .quaver),
                                           Note(value: .g2, duration: .quaver),
                                           Note(value: .fSharp2, duration: .quaver),
                                           Note(value: .g2, duration: .dottedMinim),
                                           Note(value: .e3, duration: .quaver),
                                           Note(value: .e3, duration: .quaver),
                                           Note(value: .d3, duration: .dottedCrotchet),
                                           Note(value: .e3, duration: .quaver),
                                           Note(value: .d3, duration: .crotchet),
                                           Note(value: .c3, duration: .crotchet),
                                           Note(value: .b2, duration: .dottedCrotchet),
                                           Note(value: .c3, duration: .quaver),
                                           Note(value: .d3, duration: .crotchet),
                                           Note(value: .d3, duration: .crotchet),
                                           Note(value: .e3, duration: .crotchet),
                                           Note(value: .e3, duration: .crotchet),
                                           Note(value: .d3, duration: .quaver),
                                           Note(value: .c3, duration: .quaver),
                                           Note(value: .b2, duration: .quaver),
                                           Note(value: .a2, duration: .quaver),
                                           Note(value: .g2, duration: .minim),
                                           Note(value: .fSharp2, duration: .crotchet),
                                           Note(value: .d2, duration: .quaver),
                                           Note(value: .d2, duration: .quaver),
                                           Note(value: .g2, duration: .crotchet),
                                           Note(value: .d2, duration: .crotchet),
                                           Note(value: .g2, duration: .crotchet),
                                           Note(value: .a2, duration: .crotchet),
                                           Note(value: .b2, duration: .minim),
                                           Note(value: .a2, duration: .crotchet),
                                           Note(value: .b2, duration: .quaver),
                                           Note(value: .c3, duration: .quaver),
                                           Note(value: .d3, duration: .crotchet),
                                           Note(value: .g2, duration: .crotchet),
                                           Note(value: .b2, duration: .quaver),
                                           Note(value: .a2, duration: .quaver),
                                           Note(value: .g2, duration: .quaver),
                                           Note(value: .fSharp2, duration: .quaver),
                                           Note(value: .g2, duration: .dottedMinim)])
}

extension NoteSelection {
    /// Patterns three wide from both tunes, combined in every way.
    static let standard = NoteSelection(tunes: [.theSashMyFatherWore, .theBritishGrenadiers])
}

/// The instruments the tests play, each its program's own.
extension Instrument {
    static let violin = Instrument(program: .violin)
    static let viola = Instrument(program: .viola)
    static let cello = Instrument(program: .cello)
    static let electricPiano1 = Instrument(program: .electricPiano1)
}
