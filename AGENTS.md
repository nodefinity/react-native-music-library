# Agent Guidelines

## Repository layout

- `src/` — TypeScript public interface, TurboModule spec, option normalization, web fallback, and JS tests.
- `ios/` — iOS native implementation. `MusicLibrary.mm` is the Objective-C++ TurboModule bridge; Swift files under `tracks/`, `albums/`, `artists/`, `artwork/`, and `models/` implement MediaPlayer/AVFoundation access and artwork loading.
- `android/` — Android native implementation. Kotlin modules under `tracks/`, `albums/`, `artists/`, `models/`, and `utils/` implement MediaStore access, metadata extraction, permissions, and React Native conversion.
- `example/` — React Native example app for manual verification across tracks, albums, artists, player, and lyrics.
- `docs/` — Docusaurus public documentation site.

## Conventions

- **Domain & decisions**: Follow terminology in root `CONTEXT.md`, and respect `docs/adr/` when present.
- **Issue tracker**: GitHub Issues on `nodefinity/react-native-music-library` via `gh` CLI (default triage labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`).
- **Verification**: Run `yarn typecheck`, `yarn lint`, and `yarn test` for JS/TS changes.
