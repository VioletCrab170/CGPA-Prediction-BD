import 'dart:convert';
import 'dart:io';

import 'package:cgpa_predictor_bd/data/models.dart';
import 'package:cgpa_predictor_bd/data/storage.dart';
import 'package:cgpa_predictor_bd/state/providers.dart';
import 'package:cgpa_predictor_bd/widgets/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = Catalog.parse(File('assets/grading.json').readAsStringSync());

  ProviderContainer make([MemoryStorage? storage]) {
    final c = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(storage ?? MemoryStorage()),
        catalogProvider.overrideWithValue(catalog),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('session', () {
    test('first launch: UIU, one course with the top grade', () {
      final c = make();
      expect(c.read(selectedUniversityProvider).id, 'uiu');
      final s = c.read(sessionProvider);
      expect(s.courses, hasLength(1));
      expect(s.courses.single.grade, 'A');
    });

    test('finish semester folds the term into standing and records it', () {
      final c = make();
      final n = c.read(sessionProvider.notifier);
      n.setCompletedCredits(60);
      n.setCurrentCgpa(3.0);
      // default course: 3 cr A (4.0) -> (180 + 12) / 63
      expect(n.finishSemester(), isTrue);
      final s = c.read(sessionProvider);
      expect(s.completedCredits, 63);
      expect(s.currentCgpa, closeTo(192 / 63, 1e-9));
      expect(s.history, hasLength(1));
      expect(s.history.single.termGpa, 4.0);
      expect(s.courses, hasLength(1));
      expect(s.remainingCredits, 27); // 30 - 3
    });

    test('finish semester with no credits does nothing', () {
      final c = make();
      final n = c.read(sessionProvider.notifier);
      n.clearCourses();
      expect(n.finishSemester(), isFalse);
      expect(c.read(sessionProvider).history, isEmpty);
    });

    test('undo restores the state before finish semester', () {
      final c = make();
      final n = c.read(sessionProvider.notifier);
      n.setCompletedCredits(60);
      n.setCurrentCgpa(3.0);
      final coursesBefore = c.read(sessionProvider).courses;
      n.finishSemester();
      expect(n.undo(), isTrue);
      final s = c.read(sessionProvider);
      expect(s.completedCredits, 60);
      expect(s.currentCgpa, 3.0);
      expect(s.history, isEmpty);
      expect(s.courses.single.id, coursesBefore.single.id);
      expect(n.undo(), isFalse, reason: 'undo is one step only');
    });

    test('undo last semester brings back standing and courses', () {
      final c = make();
      final n = c.read(sessionProvider.notifier);
      n.setCompletedCredits(30);
      n.setCurrentCgpa(3.5);
      n.addCourse();
      n.finishSemester();
      expect(n.undoLastSemester(), isTrue);
      final s = c.read(sessionProvider);
      expect(s.completedCredits, 30);
      expect(s.currentCgpa, 3.5);
      expect(s.courses, hasLength(2));
      expect(s.history, isEmpty);
    });

    test('remove and clear can be undone', () {
      final c = make();
      final n = c.read(sessionProvider.notifier);
      n.addCourse();
      final id = c.read(sessionProvider).courses.first.id;
      n.removeCourse(id);
      expect(c.read(sessionProvider).courses, hasLength(1));
      n.undo();
      expect(c.read(sessionProvider).courses, hasLength(2));
      n.clearCourses();
      expect(c.read(sessionProvider).courses, isEmpty);
      n.undo();
      expect(c.read(sessionProvider).courses, hasLength(2));
    });

    test('switching university keeps every grade valid', () {
      final c = make();
      c.read(sessionProvider); // start listening
      c
          .read(sessionProvider.notifier)
          .updateCourse(
            c.read(sessionProvider).courses.first.copyWith(grade: 'C-'),
          );
      c
          .read(settingsProvider.notifier)
          .selectUniversity('ewu'); // UGC has no C-
      final course = c.read(sessionProvider).courses.first;
      expect(c.read(selectedUniversityProvider).hasGrade(course.grade), isTrue);
    });

    test('history survives a restart and a corrupted session starts fresh', () {
      final storage = MemoryStorage();
      final c1 = make(storage);
      final n = c1.read(sessionProvider.notifier);
      n.setCompletedCredits(60);
      n.setCurrentCgpa(3.0);
      n.finishSemester();

      final c2 = make(storage);
      expect(c2.read(sessionProvider).history, hasLength(1));
      expect(c2.read(sessionProvider).completedCredits, 63);

      storage.values['session'] = '{not json';
      final c3 = make(storage);
      expect(c3.read(sessionProvider).courses, hasLength(1));
      expect(c3.read(sessionProvider).history, isEmpty);
    });

    test('negative or non-finite saved numbers are reset to 0', () {
      final storage = MemoryStorage()
        ..values['session'] = jsonEncode({
          'completedCredits': -5,
          'currentCgpa': 3.2,
          'courses': [],
        });
      final c = make(storage);
      expect(c.read(sessionProvider).completedCredits, 0);
    });

    test('a deleted custom university falls back to UIU', () {
      final c = make();
      final custom = University(
        id: 'custom_1',
        name: 'Test',
        shortName: 'T',
        color: const Color(0xFF00897B),
        grades: catalog.schemes['ugc']!,
        isCustom: true,
      );
      c.read(customUniversitiesProvider.notifier).upsert(custom);
      c.read(settingsProvider.notifier).selectUniversity('custom_1');
      expect(c.read(selectedUniversityProvider).id, 'custom_1');
      c.read(customUniversitiesProvider.notifier).delete('custom_1');
      expect(c.read(selectedUniversityProvider).id, 'uiu');
    });

    test('an unknown saved university id falls back to UIU', () {
      final storage = MemoryStorage()..values['universityId'] = 'gone';
      expect(make(storage).read(selectedUniversityProvider).id, 'uiu');
    });
  });

  group('extras', () {
    test('trimester labels follow the finish month', () {
      SemesterRecord at(int m) => SemesterRecord(
        finishedAt: DateTime(2026, m, 15),
        termCredits: 3,
        termGpa: 4,
        creditsBefore: 0,
        cgpaBefore: 0,
        creditsAfter: 3,
        cgpaAfter: 4,
        courses: const [],
      );
      expect(at(1).label, 'Spring 2026');
      expect(at(4).label, 'Spring 2026');
      expect(at(5).label, 'Summer 2026');
      expect(at(8).label, 'Summer 2026');
      expect(at(9).label, 'Fall 2026');
      expect(at(12).label, 'Fall 2026');
    });

    test('reset clears everything but can be undone', () {
      final c = make();
      final n = c.read(sessionProvider.notifier);
      n.setCompletedCredits(60);
      n.setCurrentCgpa(3.2);
      n.finishSemester();
      n.resetAll();
      var s = c.read(sessionProvider);
      expect(s.completedCredits, 0);
      expect(s.history, isEmpty);
      expect(s.courses, hasLength(1));
      n.undo();
      s = c.read(sessionProvider);
      expect(s.completedCredits, 63);
      expect(s.history, hasLength(1));
    });

    test('marks to grade uses each scale', () {
      University u(String id) =>
          catalog.universities.firstWhere((x) => x.id == id);
      expect(u('uiu').gradeForPercent(84).letter, 'B+'); // UIU B+ 82-85
      expect(u('ewu').gradeForPercent(84).letter, 'A+'); // UGC A+ 80+
      expect(u('nsu').gradeForPercent(84).letter, 'B');
      expect(u('uiu').gradeForPercent(100).letter, 'A');
      expect(u('uiu').gradeForPercent(0).letter, 'F');
      expect(u('uiu').gradeForPercent(54.99).letter, 'F');
    });

    test('Bangla digits are accepted', () {
      expect(toAsciiDigits('৩.৪৫'), '3.45');
      const f = DecimalInputFormatter();
      expect(
        f
            .formatEditUpdate(
              TextEditingValue.empty,
              const TextEditingValue(text: '৩.৫'),
            )
            .text,
        '3.5',
      );
    });
  });

  group('DecimalInputFormatter', () {
    const f = DecimalInputFormatter();
    TextEditingValue v(String s) => TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
    String apply(String before, String after) =>
        f.formatEditUpdate(v(before), v(after)).text;

    test('accepts normal values', () {
      expect(apply('', '3'), '3');
      expect(apply('3', '3.'), '3.');
      expect(apply('3.4', '3.45'), '3.45');
      expect(apply('12', '120'), '120');
      expect(apply('3.45', ''), '');
    });

    test('rejects a third decimal, a second point and letters', () {
      expect(apply('3.45', '3.455'), '3.45');
      expect(apply('3.4', '3.4.'), '3.4');
      expect(apply('3', '3a'), '3');
      expect(apply('999', '9999'), '999');
      expect(apply('', '-1'), '');
    });

    test('reads a comma as a decimal point', () {
      expect(apply('3', '3,5'), '3.5');
    });

    test('rejects a whole pasted value that does not fit', () {
      expect(apply('', '3.4567'), '');
    });
  });
}
