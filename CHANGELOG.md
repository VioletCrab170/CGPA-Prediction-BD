# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-11-28

First release.

### Added
- CGPA prediction from completed credits, current CGPA and this semester's
  courses, using each university's grade points and retake rule.
- 27 built-in Bangladeshi universities across 7 grading schemes; UIU is the
  default.
- Custom universities: add a missing one or copy and fix a listed one, with
  validation. Stored on the device.
- Target planner with the required average and the lowest grade that reaches it.
- Finish semester with history (Spring / Summer / Fall labels), a trend line,
  Undo, and Reset data.
- Marks-% → grade helper, copy result on long press, Bangla digit input.
- Material 3 theme from the university's color, with light, dark and system modes.
- Animations that turn off with the system "Remove animations" setting.
- Two Android editions: `ads` (AdMob banner, capped interstitial, UMP consent)
  and `pro` (no ads).
- App icon (adaptive and themed on Android) and in-app logo.

### Fixed
- Release builds crashed on launch because R8 removed WorkManager's database
  constructor. Fixed with keep rules in `android/app/proguard-rules.pro`.

[Unreleased]: https://github.com/VioletCrab170/CGPA-Prediction-BD/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/VioletCrab170/CGPA-Prediction-BD/releases/tag/v1.0.0
