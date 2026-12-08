# ``PerformanceTestSupport``

Test a performance's timing and choices exactly, without waiting or making a sound.

## Overview

A ``ManualClock`` only moves on when a test advances it. Give it to a `PauseGate` and a
`SoundBank`, and the performance's timing can be checked to the instant. ``RecordingSpeech`` stands
in for the speech synthesizer, recording what it's asked to recite, in which voice and when.
``SeededRandomNumberGenerator`` makes the composer's random choices repeatable.

```swift
let clock = ManualClock()
let gate = PauseGate(clock: clock)
let speech = RecordingSpeech(clock: clock, gate: gate)
var generator = SeededRandomNumberGenerator(seed: 42)
```

Add this product to test targets only.

## Topics

### Time

- ``ManualClock``

### Speech

- ``RecordingSpeech``

### Randomness

- ``SeededRandomNumberGenerator``
