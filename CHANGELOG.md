# Changelog

All notable changes to PerformanceKit are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.4.1] - 2026-12-23

### Fixed

- `speak(_:in:pace:pan:volume:)` no longer hangs on the 27.3 releases.
  `AVSpeechSynthesizer.write` no longer sends an empty buffer after the last
  one, so each utterance now also ends when the synthesizer's delegate reports
  that it finished or was cancelled.

## [0.4.0] - 2026-12-12

### Added

- `MelodicStyle`, an optional part of `NotePatterns` (format version 2). It
  captures each tune's key, scale, note-to-note tendencies, leap recovery,
  register, pauses and repetition, pooled by mood.
- Tunes can include rests.
- `performance-patterns` checks that generated melodies don't reproduce the
  tunes, and prints the full path of the file it writes.

### Changed

- The `Composer` uses the melodic style to stay in key, move smoothly, rest
  and repeat its own motifs.

## [0.3.1] - 2026-12-10

### Changed

- README: how to add `NotePatterns` to an asset catalog, run the tool once and
  commit its JSON, and remove old `Tune` values when upgrading.

## [0.3.0] - 2026-12-10

### Added

- `NotePatterns`, which hold only what the `Composer` uses: pitches by
  frequency and the interval and duration patterns, combined across tunes,
  with no titles, note order or link between rhythm and pitch. Load them from
  JSON, including a data asset with `NotePatterns.asset(named:)`.
- The `PerformancePatterns` library and the `performance-patterns` tool, which
  turn tunes written as text into `NotePatterns` without the tunes shipping in
  your app.
- `WeightedSet` and `Vector` are `Codable` and `Sendable`.

### Changed

- **Breaking:** `NoteSelection(tunes:)` is replaced by
  `NoteSelection(patterns:operations:tempo:)`.
- **Breaking:** `Tune` moved from `PerformanceMusic` to `PerformancePatterns`.

### Migrating

Run `performance-patterns` on your tunes, add the resulting
`NotePatterns.json` to your asset catalog as a data asset, and pass it to
`NoteSelection(patterns:)`.

## [0.2.2] - 2026-12-08

### Changed

- Added DocC catalogs, filled doc-comment gaps, and expanded the README with
  installation steps and an example.
- Replaced an app-specific score fixture with a generic test score.

## [0.2.1] - 2026-12-07

### Fixed

- Stopping speech players no longer causes a priority inversion. The stop
  runs on a Default-QoS queue, matching the audio thread.

## [0.2.0] - 2026-12-07

### Added

- Initial release: utilities, music and speech for performances, under the
  MIT licence.

[Unreleased]: https://github.com/michaelthscott/PerformanceKit/compare/0.4.1...HEAD
[0.4.1]: https://github.com/michaelthscott/PerformanceKit/compare/0.4.0...0.4.1
[0.4.0]: https://github.com/michaelthscott/PerformanceKit/compare/0.3.1...0.4.0
[0.3.1]: https://github.com/michaelthscott/PerformanceKit/compare/0.3.0...0.3.1
[0.3.0]: https://github.com/michaelthscott/PerformanceKit/compare/0.2.2...0.3.0
[0.2.2]: https://github.com/michaelthscott/PerformanceKit/compare/0.2.1...0.2.2
[0.2.1]: https://github.com/michaelthscott/PerformanceKit/compare/0.2.0...0.2.1
[0.2.0]: https://github.com/michaelthscott/PerformanceKit/releases/tag/0.2.0
