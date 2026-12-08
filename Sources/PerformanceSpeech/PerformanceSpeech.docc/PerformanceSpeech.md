# ``PerformanceSpeech``

Recite a work theatrically in synthesised voices, one for each role, each standing in its own place in stereo.

## Overview

A ``Declamation`` shapes a part for recitation. It slows the stressed words so that they stand out,
pauses at punctuation and at the end of the part, and follows a pitch contour that ends according
to the part's last mark and its ``PartPosition`` in its passage. A ``DeclamationStyle`` holds the
settings that control this shaping. The ``SSMLRenderer`` writes the result as SSML, so that a single
utterance carries every word's pitch, rate and pause.

``Speakers`` gives each role a voice, as each role's ``RoleConfiguration`` describes. A role is
recited by the enhanced download of one of its preferred voices. Until one is installed, other
voices in the role's language stand in, and the ``VoiceDownloadNotice`` tells the listener where to
download the missing voices.

The ``SpeechSynthesizer`` recites each part in its role's voice, at the role's pace and volume and
from where the role stands in stereo. It conforms to ``SpeechSynthesizing``, so tests can stand in
for it.

```swift
var declamation = Declamation(string: "Is anyone there?", position: .final)
declamation.baseline = Declamation.baseline(for: events)
await synthesizer.speak(declamation,
                        in: speakers.speaker(forRole: 0).voice,
                        pace: speakers.pace(forRole: 0),
                        pan: speakers.pan(forRole: 0),
                        volume: speakers.volume(forRole: 0))
```

## Topics

### Shaping a Part

- ``Declamation``
- ``DeclamationStyle``
- ``DeclaimedWord``
- ``PartPosition``
- ``WordMark``
- ``CorrectPronunciation``
- ``SSMLRenderer``

### Speaking

- ``SpeechSynthesizing``
- ``SpeechSynthesizer``

### Roles and Voices

- ``Speakers``
- ``RoleConfiguration``
- ``Speaker``
- ``MissingVoice``
- ``VoiceNotation``
- ``VoiceTurns``

### Choosing Voices

- ``VoiceSelection``
- ``VoiceDescription``
- ``VoiceDownloadNotice``
