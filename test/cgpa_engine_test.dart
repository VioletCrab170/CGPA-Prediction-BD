import 'dart:io';

import 'package:cgpa_predictor_bd/core/cgpa_engine.dart';
import 'package:cgpa_predictor_bd/data/models.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = Catalog.parse(File('assets/grading.json').readAsStringSync());
  University uni(String id) =>
      catalog.universities.firstWhere((u) => u.id == id);
  Course course(
    String grade,
    double cr, {
    bool retake = false,
    String old = 'F',
  }) => Course(
    id: grade + cr.toString(),
    name: 'x',
    credits: cr,
    grade: grade,
    isRetake: retake,
    oldGrade: old,
  );

  group('catalog', () {
    test('UIU is present and is the default', () {
      expect(
        catalog.universities.any((u) => u.id == kDefaultUniversityId),
        isTrue,
      );
      expect(uni('uiu').pointFor('A-'), 3.67);
    });

    test('every scale is ordered high to low and ends at 0%', () {
      for (final u in catalog.universities) {
        final g = u.grades;
        for (var i = 1; i < g.length; i++) {
          expect(g[i].minPercent, lessThan(g[i - 1].minPercent), reason: u.id);
          expect(g[i].point, lessThanOrEqualTo(g[i - 1].point), reason: u.id);
        }
        expect(g.last.minPercent, 0, reason: u.id);
        expect(g.last.point, 0, reason: u.id);
      }
    });

    test('ids are unique', () {
      final ids = catalog.universities.map((u) => u.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });

  group('predict', () {
    test('new courses add credits and points', () {
      // 60 cr at 3.45 = 207 points. + 3 cr A (4.0) + 3 cr B (3.0) = 228 / 66
      final p = CgpaEngine.predict(
        completedCredits: 60,
        currentCgpa: 3.45,
        courses: [course('A', 3), course('B', 3)],
        university: uni('uiu'),
      );
      expect(p.cgpa, closeTo(228 / 66, 1e-9));
      expect(p.termGpa, closeTo(3.5, 1e-9));
      expect(p.totalCredits, 66);
      expect(p.delta, closeTo(228 / 66 - 3.45, 1e-9));
    });

    test('same letter means different points at different universities', () {
      Prediction args(University u) => CgpaEngine.predict(
        completedCredits: 0,
        currentCgpa: 0,
        courses: [course('A', 3)],
        university: u,
      );
      expect(args(uni('uiu')).cgpa, 4.0); // A = 4.00 at UIU
      expect(args(uni('ewu')).cgpa, 3.75); // A = 3.75 on the UGC scale
    });

    test('replace retake swaps old points and keeps credits', () {
      // 30 cr at 3.00 = 90 points; retake 3 cr F -> B (3.0): +9 points, credits stay 30
      final p = CgpaEngine.predict(
        completedCredits: 30,
        currentCgpa: 3.0,
        courses: [course('B', 3, retake: true, old: 'F')],
        university: uni('uiu'),
      );
      expect(p.totalCredits, 30);
      expect(p.cgpa, closeTo(99 / 30, 1e-9));
    });

    test('countBoth retake adds credits like a new course', () {
      final countBoth = University(
        id: 'x',
        name: 'X',
        shortName: 'X',
        color: const Color(0xFF000000),
        grades: uni('ewu').grades,
        retakeRule: RetakeRule.countBoth,
      );
      final p = CgpaEngine.predict(
        completedCredits: 30,
        currentCgpa: 3.0,
        courses: [course('B', 3, retake: true, old: 'F')],
        university: countBoth,
      );
      expect(p.totalCredits, 33);
      expect(p.cgpa, closeTo((90 + 9) / 33, 1e-9));
    });

    test('retake with no history falls back to a new course', () {
      final p = CgpaEngine.predict(
        completedCredits: 0,
        currentCgpa: 0,
        courses: [course('A', 3, retake: true, old: 'C')],
        university: uni('uiu'),
      );
      expect(p.cgpa, 4.0);
      expect(p.totalCredits, 3);
    });

    test('unknown letters and zero credits are ignored', () {
      final p = CgpaEngine.predict(
        completedCredits: 10,
        currentCgpa: 3.0,
        courses: [course('Z', 3), course('A', 0)],
        university: uni('uiu'),
      );
      expect(p.cgpa, 3.0);
      expect(p.termCredits, 0);
    });

    test('no data gives 0 instead of NaN', () {
      final p = CgpaEngine.predict(
        completedCredits: 0,
        currentCgpa: 0,
        courses: const [],
        university: uni('uiu'),
      );
      expect(p.cgpa, 0);
      expect(p.termGpa, 0);
    });
  });

  group('target', () {
    test('required average', () {
      // 60 at 3.0 -> 3.5 over 30 more: (3.5*90 - 180) / 30 = 4.5
      expect(
        CgpaEngine.requiredAverage(
          completedCredits: 60,
          currentCgpa: 3.0,
          targetCgpa: 3.5,
          remainingCredits: 30,
        ),
        closeTo(4.5, 1e-9),
      );
      expect(
        CgpaEngine.requiredAverage(
          completedCredits: 60,
          currentCgpa: 3.0,
          targetCgpa: 3.2,
          remainingCredits: 30,
        ),
        closeTo(3.6, 1e-9),
      );
    });

    test('no remaining credits returns null', () {
      expect(
        CgpaEngine.requiredAverage(
          completedCredits: 60,
          currentCgpa: 3,
          targetCgpa: 3.5,
          remainingCredits: 0,
        ),
        isNull,
      );
    });

    test('lowest grade that meets an average', () {
      expect(CgpaEngine.lowestGradeFor(3.6, uni('uiu'))!.letter, 'A-'); // 3.67
      expect(CgpaEngine.lowestGradeFor(3.6, uni('ewu'))!.letter, 'A'); // 3.75
      expect(CgpaEngine.lowestGradeFor(4.2, uni('uiu')), isNull);
    });
  });
}
