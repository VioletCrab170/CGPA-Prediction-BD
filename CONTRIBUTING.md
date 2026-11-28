# Contributing

Thanks for helping. This guide covers how the repository is organised and
what a change needs before it can be merged.

## Branches

`main` is always releasable: it builds, the analyzer is clean and every test
passes. Nobody pushes to it directly; changes arrive through pull requests.

Work on a short-lived branch cut from `main`:

| Prefix | Use for | Example |
|---|---|---|
| `feat/` | new features | `feat/bangla-translation` |
| `fix/` | bug fixes | `fix/retake-zero-credits` |
| `data/` | grading scales and universities | `data/add-ewu-v2-scale` |
| `docs/` | documentation only | `docs/release-steps` |
| `chore/` | tooling, dependencies, CI | `chore/bump-flutter` |

Delete the branch after it's merged.

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/):

```
<type>(<optional scope>): <what changed, in the imperative>

<optional body: why, and anything a reviewer should know>
```

Types: `feat`, `fix`, `data`, `docs`, `test`, `refactor`, `perf`, `chore`,
`ci`, `build`. Scopes that fit this codebase: `engine`, `predict`, `target`,
`settings`, `editor`, `ads`, `theme`, `android`, `ios`.

```
fix(engine): treat a retake with no completed credits as a new course
data: confirm NSU scale against the 2026 academic handbook
feat(ads): cap interstitials to one per three minutes
```

Keep one logical change per commit.

## Before you open a pull request

Run the same checks CI runs:

```bash
dart format lib test
flutter analyze
flutter test
flutter test --dart-define=ADS=false
```

Then check the following:

- [ ] New logic has tests. Engine and validator changes need unit tests;
      UI behaviour needs a widget test.
- [ ] Both editions still work. Anything touching ads stays behind
      `kAdsEnabled` / `AdService.supported`.
- [ ] Nothing animates when "Remove animations" is on. Use `Motion.of(context, …)`
      for durations, and don't give `AnimatedSize` a zero duration.
- [ ] No new package unless it's essential. The app is meant to stay small.
- [ ] Grading changes follow [docs/GRADING_DATA.md](docs/GRADING_DATA.md) and
      cite a source.
- [ ] Release-only behaviour was checked with `flutter build apk --release`
      when touching Android config, ProGuard rules or plugins.
      R8 can break things that debug builds hide.
- [ ] `CHANGELOG.md` has a line under **Unreleased**.

## Code style

- Follow `analysis_options.yaml` (flutter_lints) and `dart format`.
- Keep `lib/core` free of Flutter imports so it stays easy to test.
- Shared widgets and design tokens go in `lib/widgets/components.dart`
  (`Gap`, `AppRadius`, `Motion`); avoid new magic numbers in screens.
- User-facing text: short, plain sentences that say what happens
  ("Semester saved", not "Operation completed successfully").

## Reporting problems

Open an issue with the matching template. A wrong grading scale is the most
useful report: include the university, the correct table and a link to the
official source.
