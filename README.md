# PerformanceKit

The engine behind performances of words with music composed live: a recitation in synthesised
voices, accompanied by instruments on a General MIDI SoundFont, each playing melodies composed from
the patterns of some tunes.

It was taken out of [The Ballad of Connaught Square](https://github.com/michaelthscott/The-Ballad-of-Connaught-Square-Player)
and is first used by Teddy's Diary.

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

## Licence

MIT, as in LICENSE, except for these bundled resources, which keep their own licences:

| Resource | Source | Licence |
| --- | --- | --- |
| `GeneralUser GS MuseScore v1.442.sf2` | [GeneralUser GS](https://schristiancollins.com/generaluser.php) MuseScore v1.442, © 2012 S. Christian Collins | GeneralUser GS License v2.0, in `Sources/PerformanceMusic/Resources/GeneralUser GS LICENSE.txt` |