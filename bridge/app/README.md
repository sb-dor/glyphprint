# Glyphprint Bridge

The desktop app of the [bridge](../README.md): settings, a tray icon and a start
at sign-in switch around the server in [`../server`](../server).

- [Download](https://github.com/sb-dor/glyphprint/releases)
- [Install and set up](https://sb-dor.github.io/glyphprint/bridge-app)

## Develop

```bash
flutter test
```

```bash
flutter run -d macos
```

The icons are drawn by `python3 tool/make_icons.py` (needs Pillow).

## Release

Set `version` in `pubspec.yaml`, merge into `main`, then push a tag
`bridge-v<version>`. CI builds the three systems and creates the pre-release.
