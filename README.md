# fingerprint

Use this package when you need the canonical bytes of a Swift value, so that equal values give equal bytes.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/fingerprint", branch: "main")`
- `.product(name: "Fingerprint", package: "fingerprint")`
- `.product(name: "Fingerprint Test Support", package: "fingerprint")`

## Products

- `Fingerprint` (library)
- `Fingerprint Test Support` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Fingerprint

- `Fingerprint` (enum)
- `Fingerprint.Canonical` (protocol)
- `Fingerprint.Writer` (class)
- `Fingerprint.Written` (protocol)

### Fingerprint_Test_Support

- `Fingerprint.Laws` (enum)

## Laws

- `Fingerprint.Laws.canonical(_:_:properties:)`
- `Fingerprint.Laws.copy(_:)`
- `Fingerprint.Laws.equal(_:_:)`
- `Fingerprint.Laws.pieces(_:)`
- `Fingerprint.Laws.written(_:_:properties:)`
