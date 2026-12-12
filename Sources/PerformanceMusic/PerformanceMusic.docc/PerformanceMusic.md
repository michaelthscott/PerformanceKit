# ``PerformanceMusic``

Compose music live from note patterns, and play it on a General MIDI SoundFont around a recitation.

## Overview

A ``Score`` is a cue sheet for a work, written in Markdown. Each of its sections says when the part
begins to be recited and which instruments play around it, and for how long. The app names the
sections after its own structure and looks each one up as an ``Interlude`` when something is
recited in it, or as an ``Intermission`` when nothing is.

The ``Arranger`` turns an interlude into an ``Event`` for each instrument. Each event has a melody
that a ``Composer`` composes from the patterns of intervals and durations in the ``NotePatterns``
that a ``NoteSelection`` names. The ``EventPlayer`` then plays the events on the ``SoundBank`` while the
part is recited. Each instrument plays its own melody in a task of its own.

```swift
let score = try Score(markdown: markdown, notes: NoteSelection(patterns: .asset(named: "NotePatterns")))
var arranger = Arranger(score: score)
let events = arranger.events(for: try score.interlude("Verse"), partDuration: .seconds(4))
try await SoundBank.shared.warmUp(score.instruments)
let melodies = await EventPlayer.play(events, on: .shared, alongside: recitation)
```

The package has no tunes or scores of its own, and never sees an app's tunes. Each app makes its
note patterns privately from its own tunes with the `performance-patterns` tool, in the
`PerformancePatterns` module, and ships only the patterns.

## Topics

### Scores

- ``Score``
- ``Score/init(markdown:instruments:notes:selections:)``
- ``ScoreSection``
- ``Interlude``
- ``Intermission``
- ``Track``
- ``Stretch``
- ``Moment``
- ``ScoreError``

### Composing

- ``Arranger``
- ``Composer``
- ``NoteSelection``
- ``Assignment``
- ``Event``

### Note Patterns

- ``NotePatterns``
- ``MelodicStyle``
- ``Vector``
- ``NoteDurationVector``
- ``NoteIntervalVector``
- ``NoteDurationVectors``
- ``NoteIntervalVectors``

### Notes

- ``Note``
- ``NoteValue``
- ``NoteDuration``
- ``NoteInterval``
- ``NoteVelocity``

### Instruments

- ``Instrument``
- ``InstrumentName``

### Playing

- ``SoundBank``
- ``SoundBankError``
- ``EventPlayer``
- ``MIDIEvent``
