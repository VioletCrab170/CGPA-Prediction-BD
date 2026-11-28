# Grading data

All built-in universities and grade scales live in
[`assets/grading.json`](../assets/grading.json). The app reads it at start-up;
no code change is needed to add a university or fix a scale.

## File format

```json
{
  "version": "2026-11-13",
  "schemes": {
    "ugc": {
      "label": "UGC uniform",
      "grades": [["A+", 80, 4.0], ["A", 75, 3.75], ..., ["F", 0, 0.0]]
    }
  },
  "universities": [
    {
      "id": "ewu",
      "name": "East West University",
      "short": "EWU",
      "scheme": "ugc",
      "retake": "replace",
      "color": "#307AD5",
      "colorSource": "ewubd.edu",
      "verified": true
    }
  ]
}
```

**Scheme** (`schemes.<key>`): a grade table shared by several universities.

- `label`: shown in the university list, e.g. "UGC uniform".
- `grades`: rows of `[letter, minimum %, grade point]`, highest first.

**University**:

| Field | Meaning |
|---|---|
| `id` | Unique, lowercase, never changes. Saved on users' phones. |
| `name`, `short` | Full name and short name for the app bar (8 characters or fewer). |
| `scheme` | Key into `schemes`. |
| `retake` | `replace` (new grade replaces the old one) or `countBoth` (both attempts count). |
| `color` | Theme seed color, `#RRGGBB`. |
| `colorSource` | `official`, the website it was sampled from, or `approximate`. |
| `verified` | `true` only when the scale was confirmed against an official source. The app shows a "not confirmed" note otherwise. |

## Rules

The tests in `test/cgpa_engine_test.dart` enforce these:

1. Rows go from highest to lowest; minimum % strictly decreases.
2. Grade points never increase going down the table.
3. The last row is the failing grade with minimum `0` and point `0`.
4. University IDs are unique, and `uiu` (the default) must exist.

## Adding or correcting a university

1. Find an official source: the university's academic regulations,
   registrar page or student handbook. Wikipedia and grade-converter sites
   are a starting point only.
2. If the university uses an existing scheme (most use `ugc`), add one entry
   to `universities`. Otherwise add a new scheme first.
3. Set `verified: true` only if you checked the official source. Put the
   source URL in the pull request description.
4. Run `flutter test`; the catalog tests check the rules above.
5. Open a pull request on a `data/` branch with a `data:` commit, for
   example `data: add Green University (UGC scale)`.

## Current status (November 2026)

| Scheme | Universities | Status |
|---|---|---|
| UGC uniform | Public universities, EWU, DIU, UAP, BUBT, AUST, GUB, SEU, NU and others | Confirmed for EWU, DIU, BUET CSE, IUT CSE; public universities follow the 2006 UGC circular |
| UIU | UIU | Secondary sources; **verify** |
| NSU | NSU | Secondary sources agree; **verify** |
| BRACU | BRAC University | Sources disagree on cutoffs; **verify** |
| IUB | IUB | **Verify** |
| AIUB v3 | AIUB (Spring 2016-17 onward) | Official (aiub.edu) |
| EDU | East Delta University | **Verify** |

ULAB is left out: its published table has overlapping bands. Students can
add it themselves as a custom university.

Only BRACU's color (`#253494`) is official. Most others were sampled from the
university's website; NSU, IUB, BUET, NU and several public universities are
approximations from the logo.

## Shipping a correction without an app update

Not built yet. The plan is to have Firebase Remote Config serve the same JSON,
so the app can override the bundled file. Until then, a corrected scale
reaches users in the next app release. Users can fix it right away in the app
with **Settings → Grading scale → Fix this scale**.
