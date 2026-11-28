import '../data/models.dart';

class Prediction {
  const Prediction({
    required this.cgpa,
    required this.currentCgpa,
    required this.termGpa,
    required this.totalCredits,
    required this.termCredits,
  });

  /// Predicted CGPA after this semester.
  final double cgpa;
  final double currentCgpa;

  /// GPA of only the courses entered for this semester.
  final double termGpa;

  /// Credits counted in the predicted CGPA.
  final double totalCredits;

  /// Credits entered for this semester (retakes included).
  final double termCredits;

  double get delta => cgpa - currentCgpa;
}

/// Pure CGPA math. No Flutter, no storage; fully unit-tested.
abstract final class CgpaEngine {
  /// Rebuilds total grade points from [completedCredits] × [currentCgpa],
  /// then applies each course using the university's grade points and retake rule.
  ///
  ///   new course          points += cr × gp(new)              credits += cr
  ///   retake, replace     points += cr × (gp(new) − gp(old))  credits unchanged
  ///   retake, countBoth   points += cr × gp(new)              credits += cr
  static Prediction predict({
    required double completedCredits,
    required double currentCgpa,
    required List<Course> courses,
    required University university,
  }) {
    final c0 = completedCredits < 0 ? 0.0 : completedCredits;
    // A typo like 34.5 must not explode the prediction: keep CGPA on the scale.
    final g0 = currentCgpa.clamp(0.0, university.maxPoint).toDouble();
    var points = c0 * g0;
    var credits = c0;
    var termPoints = 0.0;
    var termCredits = 0.0;

    for (final c in courses) {
      final gp = university.pointFor(c.grade);
      if (gp == null || c.credits <= 0) continue;
      termPoints += c.credits * gp;
      termCredits += c.credits;

      // A replaced retake swaps the old grade's points for the new one. If the
      // completed credits can't contain the old attempt (e.g. 0 entered),
      // fall back to treating it as a new course.
      if (c.isRetake &&
          university.retakeRule == RetakeRule.replace &&
          c0 >= c.credits) {
        final old = university.pointFor(c.oldGrade) ?? 0;
        points += c.credits * (gp - old);
      } else {
        points += c.credits * gp;
        credits += c.credits;
      }
    }

    return Prediction(
      cgpa: credits > 0 ? points / credits : 0,
      currentCgpa: g0,
      termGpa: termCredits > 0 ? termPoints / termCredits : 0,
      totalCredits: credits,
      termCredits: termCredits,
    );
  }

  /// Average grade point needed over [remainingCredits] to finish at [targetCgpa].
  /// Returns null when there are no remaining credits.
  static double? requiredAverage({
    required double completedCredits,
    required double currentCgpa,
    required double targetCgpa,
    required double remainingCredits,
  }) {
    if (remainingCredits <= 0) return null;
    final c0 = completedCredits < 0 ? 0.0 : completedCredits;
    return (targetCgpa * (c0 + remainingCredits) - c0 * currentCgpa) /
        remainingCredits;
  }

  /// The lowest letter whose grade point is at least [average], or null if
  /// even the top grade isn't enough.
  static GradeBand? lowestGradeFor(double average, University university) {
    GradeBand? best;
    for (final g in university.grades) {
      if (g.point >= average - 1e-9) {
        if (best == null || g.point < best.point) best = g;
      }
    }
    return best;
  }
}
