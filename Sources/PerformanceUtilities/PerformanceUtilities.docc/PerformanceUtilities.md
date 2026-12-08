# ``PerformanceUtilities``

Pause a performance, cycle through and weight its elements, and load its assets.

## Overview

A ``PauseGate`` is a gate that every timed task in a performance waits at. Pausing it takes effect
at once, and time spent paused doesn't count towards any sleep timed against it. A ``Cycle`` holds a
melody that repeats, and a ``WeightedSet`` holds patterns weighted by how often they occur, to be
chosen in proportion to their weights.

## Topics

### Pausing

- ``PauseGate``

### Cycles and Slices

- ``Cycle``
- ``ArraySliceSequence``

### Weighted Elements

- ``WeightedSet``
- ``Weighted``
- ``WeightedSetElement``
- ``SafeRawRepresentable``

### Randomness

- ``AnyRandomNumberGenerator``

### Assets

- ``assetData(_:from:)``
- ``decodeAsset(_:from:)``
- ``AssetError``
