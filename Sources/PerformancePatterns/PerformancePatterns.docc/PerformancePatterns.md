# ``PerformancePatterns``

Turn tunes into the note patterns PerformanceKit composes from, so that the tunes never reach an app.

## Overview

A ``Tune`` is read from notation, such as `D3 quaver, F#2 dotted crotchet`, with
``Tune/init(notation:title:)``. A ``PatternExtractor`` turns some tunes into `NotePatterns`, keeping
only what the `Composer` uses and making it hard to rebuild the tunes from. The
``ReconstructionCheck`` measures how much of a tune could still be rebuilt for certain, and the
``PrivacyReport`` says how far the extractor went to prevent it.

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

### Extracting Patterns

- ``PatternExtractor``
- ``PatternExtractorError``
- ``PrivacyReport``
- ``ReconstructionCheck``
