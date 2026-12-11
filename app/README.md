# Mochi Merge app

The Flutter app: one codebase for the web, Android, iOS, and desktop (Steam).

- `lib/engine.dart`: the slide-and-cuddle rules, seeded random arrivals (daily walk).
- `lib/art.dart`: every pup is SVG drawn in code. No image files.
- `lib/audio/`: music and sound effects synthesized in Dart. No audio files.
- `lib/game.dart`: game state and saving (local only: browser localStorage or on-device preferences).
- `lib/ui/`: screens.

```
flutter test                     # rules, sounds, and layouts on 11 screen sizes (light and dark, text up to 2x)
SHOTS=1 flutter test --update-goldens test/layout_test.dart   # also writes screenshots to test/goldens/
flutter build web --release --base-href /mochi-merge/ --no-web-resources-cdn --no-wasm-dry-run
```
