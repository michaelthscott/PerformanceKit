# PerformanceKit

The engine behind performances of words with music composed live: a recitation in synthesised
voices, accompanied by instruments on a General MIDI SoundFont, each playing melodies composed from
the patterns of some tunes.

## Products

| Product | Contents |
| --- | --- |
| `PerformanceUtilities` | `PauseGate`, `Cycle`, `WeightedSet`, `ArraySliceSequence`, asset loading and other helpers |
| `PerformanceMusic` | Notes, tunes, the `Composer` and `Arranger`, instruments, the `SoundBank`, the Markdown `Score`, and the `EventPlayer` that plays a cue's stretches |
| `PerformanceSpeech` | `Declamation` and its SSML, the `SpeechSynthesizer`, `Speakers` configured by role, and the `VoiceDownloadNotice` |
| `PerformanceTestSupport` | `ManualClock`, `SeededRandomNumberGenerator` and `RecordingSpeech`, for testing performances |

The package has no tunes, scores or roles of its own: each app writes its tunes, names its score's
sections after its own structure, and configures the roles that recite it.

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

// The tunes the melodies are composed from.
let tunes = [
    Tune("Air", [
        Note(value: .c3, duration: .crotchet), Note(value: .e3, duration: .quaver),
        Note(value: .g3, duration: .quaver), Note(value: .e3, duration: .minim),
        Note(value: .d3, duration: .crotchet), Note(value: .c3, duration: .semibreve),
    ]),
]

// A score with one section, in which a violin and a cello play around a recitation.
let score = try Score(markdown: """
    # A Poem

    ## Verse

    - Recite: 2s
    - Violin, Cello: 0s–end+2s
    """, notes: NoteSelection(tunes: tunes))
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

## Documentation

Each module has a DocC catalog. In Xcode, choose Product › Build Documentation to browse it in the
documentation window.

## Licence

MIT, as in LICENSE, except for these bundled resources, which keep their own licences:

| Resource | Source | Licence |
| --- | --- | --- |
| `GeneralUser GS MuseScore v1.442.sf2` | [GeneralUser GS](https://schristiancollins.com/generaluser.php) MuseScore v1.442, © 2012 S. Christian Collins | GeneralUser GS License v2.0, in `Sources/PerformanceMusic/Resources/GeneralUser GS LICENSE.txt` |
