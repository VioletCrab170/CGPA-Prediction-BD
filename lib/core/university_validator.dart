import '../data/models.dart';

class GradeRowInput {
  const GradeRowInput(this.letter, this.minPercent, this.point);

  final String letter;
  final double? minPercent;
  final double? point;
}

/// Returns plain-language problems with a custom university, or an empty list.
List<String> validateUniversity({
  required String name,
  required String shortName,
  required String hex,
  required List<GradeRowInput> rows,
}) {
  final errors = <String>[];
  if (name.trim().isEmpty) errors.add("Add the university's full name.");
  if (shortName.trim().isEmpty) {
    errors.add('Add a short name, like GUB.');
  } else if (shortName.trim().length > 8) {
    errors.add('Keep the short name to 8 characters.');
  }
  if (colorFromHex(hex) == null) {
    errors.add('Color must be a 6-digit hex code like #F68B1F.');
  }

  if (rows.length < 2) {
    errors.add('Add at least two grades, including the failing grade.');
    return errors;
  }

  final seen = <String>{};
  for (var i = 0; i < rows.length; i++) {
    final r = rows[i];
    final n = i + 1;
    final letter = r.letter.trim();
    if (letter.isEmpty) {
      errors.add('Row $n: letter is empty.');
    } else if (!seen.add(letter)) {
      errors.add('Row $n: "$letter" is used twice.');
    }
    if (r.minPercent == null || r.minPercent! < 0 || r.minPercent! > 100) {
      errors.add('Row $n: minimum % must be a number from 0 to 100.');
    }
    if (r.point == null || r.point! < 0 || r.point! > 5) {
      errors.add('Row $n: grade point must be from 0 to 5.');
    }
    if (i > 0) {
      final prev = rows[i - 1];
      if (r.minPercent != null &&
          prev.minPercent != null &&
          r.minPercent! >= prev.minPercent!) {
        errors.add('Row $n: minimum must be lower than row $i.');
      }
      if (r.point != null && prev.point != null && r.point! > prev.point!) {
        errors.add("Row $n: grade point can't be higher than row $i.");
      }
    }
  }
  if (rows.last.minPercent != 0) {
    errors.add("Last row's minimum should be 0 (the failing grade).");
  }
  return errors;
}
