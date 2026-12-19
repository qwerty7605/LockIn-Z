# LockIn Z

[![Checks](https://github.com/qwerty7605/LockIn-Z/actions/workflows/checks.yml/badge.svg)](https://github.com/qwerty7605/LockIn-Z/actions/workflows/checks.yml)

A study app for Android phones and tablets: write notes with a stylus, annotate PDFs, record lectures synced to your ink, and turn handwriting into text. Built with Flutter.

> **Status:** early development. Part 1 (canvas, drawing tools and colors) is in progress. See [docs/PLAN.md](docs/PLAN.md).

## Planned features

- Pressure-sensitive drawing: pens, pencils, brushes, highlighters, erasers, shapes, lasso, undo/redo, and blank, lined, grid or dotted paper
- PDF import, annotation and export
- Voice recording synced to your handwriting: tap the ink to hear that moment
- Handwriting to text, on the device, in the font you choose
- Moving notebooks between devices with export/import files, plus optional backup to your own Google Drive

Everything runs on the device and works offline. There is no server.

## Tech stack

Flutter and Dart · SQLite through drift · pdfrx and PDFium · ML Kit digital ink · MVVM with Provider. The full list and the reasons behind each choice are in [AGENTS.md](AGENTS.md) and [docs/DECISIONS.md](docs/DECISIONS.md).

## Running it

Requires Flutter 3.50 (stable channel) and the Android SDK.

```sh
flutter pub get
flutter run
```

## License

All rights reserved. The code is public for viewing only; see [LICENSE](LICENSE).
