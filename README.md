<p align="center">
  <img src="assets/branding/icon_1024.png" width="112" alt="CGPA Predictor BD logo">
</p>

<h1 align="center">CGPA Predictor BD</h1>

<p align="center">
  A small, offline CGPA calculator and predictor for Bangladeshi universities.<br>
  Flutter · Material 3 · Android first
</p>

---

Pick your university, enter the credits you've completed and your current CGPA,
add this semester's courses, and see your predicted CGPA. It uses your
university's own grade scale and retake rule. If your university is missing or
its scale is wrong, you can add your own; it's stored only on your phone.

## Features

- **27 universities** built in (UIU is the default), using 7 grading schemes:
  UGC uniform, UIU, NSU, BRACU, IUB, AIUB and EDU.
- **Prediction**: grade chips, a credit stepper, retakes that either replace
  the old grade or count both, and a marks-% → grade helper.
- **Target planner**: the average you need to reach a goal CGPA, and the
  lowest letter grade that gets you there.
- **Finish semester**: folds the semester into your standing, keeps a history
  (Spring / Summer / Fall) with a trend line, and has Undo.
- **Custom universities**: add a missing university or fix a listed one, with
  your own color, grade table and retake rule. Validated, stored on the device.
- **Theme follows the university's color**, in light, dark or system mode.
- **Two editions**: *ads* (free, AdMob) and *pro* (no ads), built from one codebase.
- **Lite**: five dependencies, fully offline, Bangla digits accepted, respects
  the system "Remove animations" setting.

## Quick start

Requirements: Flutter 3.47.x (stable), Android SDK, JDK 17.

```bash
git clone https://github.com/VioletCrab170/CGPA-Prediction-BD.git
cd CGPA-Prediction-BD
flutter pub get
flutter run --flavor ads      # or: --flavor pro
```

`--flavor` is required: the project has two Android flavors and Gradle won't
pick one for you.

## Editions

| | ads | pro |
|---|---|---|
| App name | CGPA Predictor | CGPA Predictor Pro |
| Application ID | `com.cgpapredictor.cgpa_predictor_bd` | `…cgpa_predictor_bd.pro` |
| Ads | AdMob banner + capped interstitial, UMP consent | None. The ad SDK never starts |
| Build | `--flavor ads` | `--flavor pro` |

The edition is a compile-time constant (`lib/app/edition.dart`), so the Dart
compiler drops ad code from the pro build. The pro Android manifest also
removes the ad SDK's auto-start provider. Because the two IDs differ, both
editions install side by side and can be published as separate Play listings.

## Building

```bash
# APKs per CPU type (smallest downloads for sideloading)
flutter build apk --release --split-per-abi --flavor ads
flutter build apk --release --split-per-abi --flavor pro

# App Bundle for the Play Store
flutter build appbundle --release --flavor ads
flutter build appbundle --release --flavor pro
```

Output: `build/app/outputs/flutter-apk/app-<abi>-<flavor>-release.apk`.
Most phones need `arm64-v8a`; `armeabi-v7a` is for old 32-bit phones.

Before publishing, read **[docs/RELEASE.md](docs/RELEASE.md)**: real AdMob IDs,
your own application ID and an upload key are required.

## Testing

```bash
flutter analyze
flutter test                          # ads edition
flutter test --dart-define=ADS=false  # pro edition
```

CI runs all three on every push and pull request
([.github/workflows/ci.yml](.github/workflows/ci.yml)).

## Project structure

```
lib/
  main.dart                      start-up: storage, catalog, ProviderScope, ads
  app/                           app shell, theme (from university color), edition
  core/                          pure logic: CgpaEngine, university validator
  data/                          models, Catalog parser, Hive storage
  state/providers.dart           Riverpod state: settings, universities, session
  features/
    predict/                     main screen, course cards
    target/                      target planner, semester history, trend line
    settings/                    theme, university, grading scale, reset
    university/                  university picker sheet, custom editor
  widgets/                       shared components, motion, logo
  ads/ad_service.dart            AdMob + consent (inactive in pro)
assets/
  grading.json                   built-in grading schemes and universities
  branding/                      logo masters, Play Store icon
android/app/src/pro/             pro-only manifest overrides
docs/                            release guide, grading data guide, design plan
test/                            engine, validator, session, edition, widget tests
```

How it fits together: `CgpaEngine` is plain Dart with no Flutter imports, so
it's easy to test. Riverpod notifiers hold the session (standing, courses,
history) and persist it to Hive on every change. The theme is rebuilt from the
selected university's seed color with Material 3's `fidelity` variant.

## Grading data

Built-in scales live in [`assets/grading.json`](assets/grading.json). Several
are marked unverified until they're checked against the registrar's handbook,
and the app shows a note for those. To add or correct a university, see
**[docs/GRADING_DATA.md](docs/GRADING_DATA.md)**.

## Troubleshooting

| Problem | Cause / fix |
|---|---|
| `flutter run` says no APK was produced | Add `--flavor ads` or `--flavor pro`. |
| Release app crashes on launch with `WorkDatabase` | R8 stripped a WorkManager constructor. Keep `android/app/proguard-rules.pro` in the build. |
| Banner never shows on your phone | An ad-blocking DNS (e.g. AdGuard Private DNS) blocks Google's ad servers. Turn it off to test. |
| Kotlin build fails with "Could not close incremental caches" | Project and pub cache on different drives (Windows). `kotlin.incremental=false` in `android/gradle.properties` handles it. |
| `google_fonts` 9.x breaks the theme | 9.x targets `material_ui`. Stay on `^8.2.1`. |

## Contributing

Branching, commit style and the pull request checklist are in
**[CONTRIBUTING.md](CONTRIBUTING.md)**. Changes are listed in
**[CHANGELOG.md](CHANGELOG.md)**.

## License

No license has been chosen yet, so all rights are reserved by the author.
Add a `LICENSE` file before accepting outside contributions or making the
repository public.
