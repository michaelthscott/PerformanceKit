# PerformanceKit

The engine behind performances of words with music composed live: a recitation in synthesised
voices, accompanied by instruments on a General MIDI SoundFont, each playing melodies composed from
the patterns of some tunes.

## Products

| Product | Contents |
| --- | --- |
| `PerformanceUtilities` | `PauseGate`, `Cycle`, `WeightedSet`, `ArraySliceSequence`, asset loading and other helpers |
| `PerformanceMusic` | Notes, `NotePatterns`, the `Composer` and `Arranger`, instruments, the `SoundBank`, the Markdown `Score`, and the `EventPlayer` that plays a cue's stretches |
| `PerformanceSpeech` | `Declamation` and its SSML, the `SpeechSynthesizer`, `Speakers` configured by role, and the `VoiceDownloadNotice` |
| `PerformanceTestSupport` | `ManualClock`, `SeededRandomNumberGenerator` and `RecordingSpeech`, for testing performances |
| `PerformancePatterns` | `Tune`, its notation, and the `PatternExtractor` that turns tunes into `NotePatterns`, used by the `performance-patterns` tool rather than by apps |

The package has no tunes, scores or roles of its own: each app makes note patterns from its own
tunes, names its score's sections after its own structure, and configures the roles that recite it.

## Requirements

iOS, macOS and visionOS 27, with Swift 6.4 tools.

## Installation

In Xcode, choose File › Add Package Dependencies…, enter `https://github.com/michaelthscott/PerformanceKit`,
and add the products your app needs to its target. In a package, add PerformanceKit to your dependencies:

```swift
dependencies: [
    .package(url: "https://github.com/michaelthscott/PerformanceKit.git", from: "0.2.1"),
],
```

Then add the products to your target, such as `.product(name: "PerformanceMusic", package: "PerformanceKit")`.
Add `PerformanceTestSupport` to test targets only.

## How a performance fits together

A performance moves through the work part by part. For each part, the app:

1. Looks up the part's section in the `Score`, as an `Interlude` if something is recited in it, or
   an `Intermission` if not.
2. Shapes the part's words into a `Declamation`, which knows how long it's expected to take.
3. Has the `Arranger` compose an `Event` for each instrument, lasting as long as the recitation.
4. Centres the declamation's pitch on the music, with `Declamation.baseline(for:)`.
5. Recites the part through the `SpeechSynthesizer`, in the voice `Speakers` gives its role, while
   the `EventPlayer` plays the events on the `SoundBank`.

```swift
import PerformanceMusic
import PerformanceSpeech

// The patterns the melodies are composed from, made privately from the app's tunes by the
// performance-patterns tool and shipped as a data asset.
let patterns = try NotePatterns.asset(named: "NotePatterns")

// A score with one section, in which a violin and a cello play around a recitation.
let score = try Score(markdown: """
    # A Poem

    ## Verse

    - Recite: 2s
    - Violin, Cello: 0s–end+2s
    """, notes: NoteSelection(patterns: patterns))
var arranger = Arranger(score: score)

// Shape the part, compose music that lasts as long as it takes to recite, then centre the
// part's pitch on the music.
let interlude = try score.interlude("Verse")
var declamation = Declamation(string: "The rain came down on the empty square.", position: .final)
let events = arranger.events(for: interlude, partDuration: declamation.expectedDuration)
declamation.baseline = Declamation.baseline(for: events)

// Recite the part over the music, on the main actor.
let speakers = Speakers(roles: [
    RoleConfiguration(name: "Narrator", language: "en-GB", preferredVoiceNames: ["Daniel"]),
])
let synthesizer = SpeechSynthesizer()
let soundBank = SoundBank.shared
try await soundBank.warmUp(score.instruments)

let recitation = Task {
    try? await soundBank.pauseGate.sleep(for: .seconds(interlude.recitationStart))
    await synthesizer.speak(declamation,
                            in: speakers.speaker(forRole: 0).voice,
                            pace: speakers.pace(forRole: 0),
                            pan: speakers.pan(forRole: 0),
                            volume: speakers.volume(forRole: 0))
}
// Where each instrument's melody stopped, for a track that continues in the next part.
let melodies = await EventPlayer.play(events, on: soundBank, alongside: recitation)
```

Pausing the sound bank's `pauseGate` holds the music and anything timed against it. Pause the
synthesizer too, to hold the speech.

The full Markdown score format is described on `Score.init(markdown:instruments:notes:selections:)`.

## Making note patterns privately

The kit never sees your tunes. It composes from `NotePatterns`: the tunes' pitches, in order of
frequency, and their patterns of intervals and durations, combined across the tunes. Make them on
your Mac with the `performance-patterns` tool, then add the JSON to your app's asset catalog as a
data asset named `NotePatterns`. Keep the tune files out of your app and its repository.

Write each tune in its own text file, as its notes and rests, separated by commas or new lines:

```
// Anything after two slashes is a comment.
D3 quaver, C3 quaver, B2 crotchet, rest quaver,
F#2 dotted crotchet, Bb2 quaver, G2 dotted minim
```

A pitch is a letter, an optional `#` or `b`, and an octave, with middle C as C3. A duration is
`breve`, `semibreve`, `dotted minim`, `minim`, `dotted crotchet`, `crotchet` or `quaver`. A rest
is `rest` and a duration: copy them from the sheet music, as they give the music room to breathe.

Each tune's key is worked out from its notes, so you needn't know it. If the tool gets one wrong, a
line such as `key: D` or `key: E minor` in the tune's file corrects it. Then, from a clone of this
package:

```sh
swift run performance-patterns -o NotePatterns.json ~/Private/Tunes/*.txt
```

The tool prints how well the patterns hide the tunes, the keys it found, and how far melodies
composed from the patterns stay from the tunes, naming none of them:

```
Patterns 3 wide from 3 tunes, allowing runs of up to 7 notes to be rebuilt.
  Intervals: longest run 13 → 7 notes, 4 patterns dropped
  Durations: longest run 6 → 6 notes, 0 patterns dropped
  2 bright (major-like) tunes: D major ×1, G major ×1
  1 dark (minor-like) tune: A minor ×1
  Each performance plays in one mood, chosen in proportion to its tunes.
  Novelty: of 200 melodies composed, the most notes in a row any shares with a tune is 6, against a limit of 7.
```

The options are `--width` (3 by default), `--max-run` (2 × width + 1 by default),
`--operations`, which keeps only some of `union`, `intersection` and `symmetricDifference`, and
`--no-style`, which leaves out the tunes' style. Run `swift run performance-patterns --help` for
details.

### The tunes' style

Besides the patterns, the tool keeps the tunes' style: tendencies they share, which keep the
melodies in key, calm and coherent behind a recitation. It measures each tune from its own home
note, so tunes in different keys add up, and counts every tune equally:

- which notes of the scale the tunes use, and which tends to follow which
- how often they turn back after a jump, which makes the melodies move smoothly
- where in their range they spend their time
- where they pause: at their rests, or in tunes without rests, on their longest notes
- how often they repeat a motif of their own

Bright (major-like) and dark (minor-like) tunes are kept apart, as blending them sounds muddled.
A composer picks one mood, and a home note, the first time it composes, so every instrument that
shares a note selection plays in the same key.

Patterns with a style are written in version 2 of the format. **Update your app's PerformanceKit
package before you replace its `NotePatterns` asset**: older versions of the kit can't read version
2. Patterns made with `--no-style` are written in version 1, which every version reads, and
version 1 patterns keep composing as they always have.

To add the patterns to your app, choose **+ › New Data Set** in its asset catalog, name the set
`NotePatterns`, and drag `NotePatterns.json` into it. Then load them with
`NotePatterns.asset(named: "NotePatterns")`, as in the example above.

Each run of the tool gives slightly different patterns, so run it once, commit the JSON to your app,
and run it again only when your tunes change.

If your app used to write its tunes as `Tune` values, delete them when you switch to patterns, so
that the tunes stop shipping with it.

### What the patterns hide, and what they don't

The patterns hold no titles, no order of notes, and nothing that ties a rhythm to a pitch. The
tool combines the tunes before writing, sorts each set so nothing shows which tune a pattern came
from, and coarsens how often each pattern occurs to 1, 2 or 3. Then, while any stretch of a tune
longer than `--max-run` notes could still be rebuilt for certain from the overlapping patterns, it
drops a rare pattern from the middle of that stretch. If it can't do that without leaving nothing
to compose from, it writes nothing.

The style holds only tendencies pooled across the tunes and rounded, such as which note tends to
follow which, never an order of notes. As a check, the tool composes 200 melodies as an app would,
and warns if any shares more than `--max-run` notes in a row with a tune.

This makes rebuilding a tune uncertain, not impossible: the patterns still carry each tune's
characteristic steps and rhythms, which is what the music is made from. A tune is hidden better
among several than alone. Because patterns are coarsened and dropped, the music drifts slightly from
what the tunes' exact patterns would give, and each run of the tool gives slightly different patterns.

## Documentation

Each module has a DocC catalog. In Xcode, choose Product › Build Documentation to browse it in the
documentation window.

## Licence

MIT, as in LICENSE, except for these bundled resources, which keep their own licences:

| Resource | Source | Licence |
| --- | --- | --- |
| `GeneralUser GS MuseScore v1.442.sf2` | [GeneralUser GS](https://schristiancollins.com/generaluser.php) MuseScore v1.442, © 2012 S. Christian Collins | GeneralUser GS License v2.0, in `Sources/PerformanceMusic/Resources/GeneralUser GS LICENSE.txt` |
