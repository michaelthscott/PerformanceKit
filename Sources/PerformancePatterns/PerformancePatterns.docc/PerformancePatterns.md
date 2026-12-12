# ``PerformancePatterns``

Turn tunes into the note patterns PerformanceKit composes from, so that the tunes never reach an app.

## Overview

A ``Tune`` is read from notation, such as `D3 quaver, F#2 dotted crotchet, rest quaver`, with
``Tune/init(notation:title:)``. Its ``Key`` is worked out from its notes, unless the notation names
it. A ``PatternExtractor`` turns some tunes into `NotePatterns`, keeping only what the `Composer`
uses and making it hard to rebuild the tunes from. A ``StyleExtractor`` works out the tunes'
`MelodicStyle`, which the extractor keeps with the patterns. The ``ReconstructionCheck`` measures
how much of a tune could still be rebuilt for certain, the ``PrivacyReport`` says how far the
extractor went to prevent it, and the ``NoveltyCheck`` composes melodies to find how much of a tune
they reproduce.

The `performance-patterns` command-line tool does all this for tunes in text files, and writes the
patterns as JSON for an app to ship:

```sh
swift run performance-patterns -o NotePatterns.json first.txt second.txt
```

Apps don't link this module. Run the tool privately, on your own Mac, and keep the tune files out of
the app and its repository.

## Topics

### Tunes

- ``Tune``
- ``Tune/init(notation:title:)``
- ``TuneNotationError``
- ``Key``

### Extracting Patterns

- ``PatternExtractor``
- ``PatternExtractorError``
- ``PrivacyReport``
- ``ReconstructionCheck``

### Extracting Style

- ``StyleExtractor``
- ``NoveltyCheck``
