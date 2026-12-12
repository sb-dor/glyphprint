# Contributing

Thanks for helping. glyphprint is a small pure-Dart package: zero runtime
dependencies, no Flutter, everything compiles to JavaScript.

## Before you open a pull request

```bash
dart pub get
dart analyze --fatal-infos
dart test            # VM
dart test -p chrome  # browser-safe tests
```

- Add a test for every change in behaviour. Layout changes are pinned by the
  golden files in `test/golden/` (`UPDATE_GOLDENS=1 dart test` rewrites them;
  review the diff before committing).
- Public members need doc comments.
- Keep commits small, with a message that says why.
- Printer-specific behaviour (a model that needs a different band size, a
  quirk) is welcome with a note in `doc/PRINTER_TESTING.md`.

## Fonts and licences

The bundled bitmap font is derived from Terminus (SIL OFL 1.1); see
`THIRD_PARTY_LICENSES.md`. Do not add glyph data or code that you cannot
license under the terms of this repository, and say where it came from in the
pull request.
