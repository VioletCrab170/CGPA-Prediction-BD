import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cgpa_engine.dart';
import '../data/models.dart';
import '../data/storage.dart';

/// Overridden in main() and in tests.
final storageProvider = Provider<AppStorage>(
  (ref) => throw UnimplementedError(),
);
final catalogProvider = Provider<Catalog>((ref) => throw UnimplementedError());

// ---------------------------------------------------------------- settings

class AppSettings {
  const AppSettings({required this.themeMode, required this.universityId});

  final ThemeMode themeMode;
  final String universityId;

  AppSettings copyWith({ThemeMode? themeMode, String? universityId}) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        universityId: universityId ?? this.universityId,
      );
}

class SettingsNotifier extends Notifier<AppSettings> {
  AppStorage get _store => ref.read(storageProvider);

  @override
  AppSettings build() {
    final mode = ThemeMode.values.firstWhere(
      (m) => m.name == _store.read('themeMode'),
      orElse: () => ThemeMode.system,
    );
    return AppSettings(
      themeMode: mode,
      universityId: _store.read('universityId') ?? kDefaultUniversityId,
    );
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    _store.write('themeMode', mode.name);
  }

  void selectUniversity(String id) {
    state = state.copyWith(universityId: id);
    _store.write('universityId', id);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

// ------------------------------------------------------ custom universities

class CustomUniversitiesNotifier extends Notifier<List<University>> {
  AppStorage get _store => ref.read(storageProvider);

  @override
  List<University> build() {
    final list = <University>[];
    for (final raw in _store.readCustomUniversities().values) {
      try {
        list.add(University.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // Skip a corrupted entry rather than crash the app.
      }
    }
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  void upsert(University u) {
    final next = [...state.where((x) => x.id != u.id), u]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    state = next;
    _store.putCustomUniversity(u.id, jsonEncode(u.toJson()));
  }

  void delete(String id) {
    state = state.where((x) => x.id != id).toList();
    _store.deleteCustomUniversity(id);
    if (ref.read(settingsProvider).universityId == id) {
      ref
          .read(settingsProvider.notifier)
          .selectUniversity(kDefaultUniversityId);
    }
  }
}

final customUniversitiesProvider =
    NotifierProvider<CustomUniversitiesNotifier, List<University>>(
      CustomUniversitiesNotifier.new,
    );

final selectedUniversityProvider = Provider<University>((ref) {
  final id = ref.watch(settingsProvider.select((s) => s.universityId));
  final custom = ref.watch(customUniversitiesProvider);
  final builtIn = ref.watch(catalogProvider).universities;
  for (final u in custom) {
    if (u.id == id) return u;
  }
  for (final u in builtIn) {
    if (u.id == id) return u;
  }
  return builtIn.firstWhere(
    (u) => u.id == kDefaultUniversityId,
    orElse: () => builtIn.first,
  );
});

// ------------------------------------------------------------------ session

/// A finished semester, kept so the student can see progress and undo it.
class SemesterRecord {
  const SemesterRecord({
    required this.finishedAt,
    required this.termCredits,
    required this.termGpa,
    required this.creditsBefore,
    required this.cgpaBefore,
    required this.creditsAfter,
    required this.cgpaAfter,
    required this.courses,
  });

  factory SemesterRecord.fromJson(Map<String, dynamic> j) => SemesterRecord(
    finishedAt: DateTime.fromMillisecondsSinceEpoch(j['finishedAt'] as int),
    termCredits: (j['termCredits'] as num).toDouble(),
    termGpa: (j['termGpa'] as num).toDouble(),
    creditsBefore: (j['creditsBefore'] as num).toDouble(),
    cgpaBefore: (j['cgpaBefore'] as num).toDouble(),
    creditsAfter: (j['creditsAfter'] as num).toDouble(),
    cgpaAfter: (j['cgpaAfter'] as num).toDouble(),
    courses: ((j['courses'] as List<dynamic>?) ?? [])
        .map((c) => Course.fromJson(c as Map<String, dynamic>))
        .toList(),
  );

  final DateTime finishedAt;
  final double termCredits;
  final double termGpa;
  final double creditsBefore;
  final double cgpaBefore;
  final double creditsAfter;
  final double cgpaAfter;
  final List<Course> courses;

  /// Bangladeshi trimester name from the finish date: Spring (Jan–Apr),
  /// Summer (May–Aug), Fall (Sep–Dec).
  String get label {
    final m = finishedAt.month;
    final term = m <= 4 ? 'Spring' : (m <= 8 ? 'Summer' : 'Fall');
    return '$term ${finishedAt.year}';
  }

  Map<String, dynamic> toJson() => {
    'finishedAt': finishedAt.millisecondsSinceEpoch,
    'termCredits': termCredits,
    'termGpa': termGpa,
    'creditsBefore': creditsBefore,
    'cgpaBefore': cgpaBefore,
    'creditsAfter': creditsAfter,
    'cgpaAfter': cgpaAfter,
    'courses': courses.map((c) => c.toJson()).toList(),
  };
}

class SessionState {
  const SessionState({
    required this.completedCredits,
    required this.currentCgpa,
    required this.courses,
    required this.targetCgpa,
    required this.remainingCredits,
    this.history = const [],
  });

  factory SessionState.fromJson(Map<String, dynamic> j) => SessionState(
    completedCredits: _nonNeg(j['completedCredits']),
    currentCgpa: _nonNeg(j['currentCgpa']),
    courses: ((j['courses'] as List<dynamic>?) ?? [])
        .map((c) => Course.fromJson(c as Map<String, dynamic>))
        .toList(),
    targetCgpa: (j['targetCgpa'] as num?)?.toDouble() ?? 3.5,
    remainingCredits: (j['remainingCredits'] as num?)?.toDouble() ?? 30,
    history: ((j['history'] as List<dynamic>?) ?? [])
        .map((h) => SemesterRecord.fromJson(h as Map<String, dynamic>))
        .toList(),
  );

  static double _nonNeg(Object? v) {
    final d = (v as num?)?.toDouble() ?? 0;
    return d.isFinite && d > 0 ? d : 0;
  }

  final double completedCredits;
  final double currentCgpa;
  final List<Course> courses;
  final double targetCgpa;
  final double remainingCredits;

  /// Finished semesters, oldest first.
  final List<SemesterRecord> history;

  SessionState copyWith({
    double? completedCredits,
    double? currentCgpa,
    List<Course>? courses,
    double? targetCgpa,
    double? remainingCredits,
    List<SemesterRecord>? history,
  }) => SessionState(
    completedCredits: completedCredits ?? this.completedCredits,
    currentCgpa: currentCgpa ?? this.currentCgpa,
    courses: courses ?? this.courses,
    targetCgpa: targetCgpa ?? this.targetCgpa,
    remainingCredits: remainingCredits ?? this.remainingCredits,
    history: history ?? this.history,
  );

  Map<String, dynamic> toJson() => {
    'completedCredits': completedCredits,
    'currentCgpa': currentCgpa,
    'courses': courses.map((c) => c.toJson()).toList(),
    'targetCgpa': targetCgpa,
    'remainingCredits': remainingCredits,
    'history': history.map((h) => h.toJson()).toList(),
  };
}

class SessionNotifier extends Notifier<SessionState> {
  AppStorage get _store => ref.read(storageProvider);
  int _seq = 0;

  /// One-step undo for destructive actions (remove, clear, finish semester).
  SessionState? _undo;

  @override
  SessionState build() {
    // Keep every course's grade valid when the university (or its scale) changes.
    ref.listen<University>(selectedUniversityProvider, (prev, next) {
      _normalize(next);
    });

    final raw = _store.read('session');
    if (raw != null) {
      try {
        final s = SessionState.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        return _normalized(s, ref.read(selectedUniversityProvider));
      } catch (_) {
        // Corrupted session: start fresh rather than crash.
      }
    }
    final uni = ref.read(selectedUniversityProvider);
    return SessionState(
      completedCredits: 0,
      currentCgpa: 0,
      courses: [_newCourse(uni, 1)],
      targetCgpa: 3.5,
      remainingCredits: 30,
    );
  }

  Course _newCourse(University uni, int n) => Course(
    id: '${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
    name: 'Course $n',
    credits: 3,
    grade: uni.grades.first.letter,
    oldGrade: uni.grades.last.letter,
  );

  void _set(SessionState s) {
    state = s;
    _store.write('session', jsonEncode(s.toJson()));
  }

  void _setWithUndo(SessionState s) {
    _undo = state;
    _set(s);
  }

  static SessionState _normalized(SessionState s, University uni) {
    final first = uni.grades.first.letter;
    final last = uni.grades.last.letter;
    return s.copyWith(
      courses: s.courses
          .map(
            (c) => c.copyWith(
              grade: uni.hasGrade(c.grade) ? c.grade : first,
              oldGrade: uni.hasGrade(c.oldGrade) ? c.oldGrade : last,
            ),
          )
          .toList(),
    );
  }

  void _normalize(University uni) => _set(_normalized(state, uni));

  void setCompletedCredits(double v) =>
      _set(state.copyWith(completedCredits: v));
  void setCurrentCgpa(double v) => _set(state.copyWith(currentCgpa: v));
  void setTargetCgpa(double v) => _set(state.copyWith(targetCgpa: v));
  void setRemainingCredits(double v) =>
      _set(state.copyWith(remainingCredits: v));

  void addCourse() {
    final uni = ref.read(selectedUniversityProvider);
    _set(
      state.copyWith(
        courses: [...state.courses, _newCourse(uni, state.courses.length + 1)],
      ),
    );
  }

  void updateCourse(Course c) => _set(
    state.copyWith(
      courses: [for (final x in state.courses) x.id == c.id ? c : x],
    ),
  );

  void removeCourse(String id) => _setWithUndo(
    state.copyWith(courses: state.courses.where((c) => c.id != id).toList()),
  );

  void clearCourses() => _setWithUndo(state.copyWith(courses: const []));

  /// Wipes standing, courses and history (undoable once). Custom universities
  /// and settings are kept.
  void resetAll() {
    final uni = ref.read(selectedUniversityProvider);
    _setWithUndo(
      SessionState(
        completedCredits: 0,
        currentCgpa: 0,
        courses: [_newCourse(uni, 1)],
        targetCgpa: 3.5,
        remainingCredits: 30,
      ),
    );
  }

  /// Folds this semester into the completed credits and CGPA, records it in
  /// history and starts a fresh semester. Returns false if there is nothing to finish.
  bool finishSemester() {
    final uni = ref.read(selectedUniversityProvider);
    // Computed here: reading predictionProvider (which watches this notifier)
    // from inside the notifier is a circular dependency.
    final p = CgpaEngine.predict(
      completedCredits: state.completedCredits,
      currentCgpa: state.currentCgpa,
      courses: state.courses,
      university: uni,
    );
    if (p.termCredits <= 0) return false;
    final record = SemesterRecord(
      finishedAt: DateTime.now(),
      termCredits: p.termCredits,
      termGpa: p.termGpa,
      creditsBefore: state.completedCredits,
      cgpaBefore: state.currentCgpa,
      creditsAfter: p.totalCredits,
      cgpaAfter: p.cgpa,
      courses: state.courses,
    );
    final remaining = state.remainingCredits - p.termCredits;
    _setWithUndo(
      state.copyWith(
        completedCredits: p.totalCredits,
        currentCgpa: p.cgpa,
        courses: [_newCourse(uni, 1)],
        remainingCredits: remaining > 0 ? remaining : state.remainingCredits,
        history: [...state.history, record],
      ),
    );
    return true;
  }

  /// Reverts the most recent finished semester: standing and courses come back.
  bool undoLastSemester() {
    if (state.history.isEmpty) return false;
    final last = state.history.last;
    _setWithUndo(
      state.copyWith(
        completedCredits: last.creditsBefore,
        currentCgpa: last.cgpaBefore,
        courses: last.courses.isEmpty ? state.courses : last.courses,
        history: state.history.sublist(0, state.history.length - 1),
      ),
    );
    return true;
  }

  /// Undoes the last remove / clear / finish / undo-semester. Returns false if none.
  bool undo() {
    final prev = _undo;
    if (prev == null) return false;
    _undo = null;
    _set(_normalized(prev, ref.read(selectedUniversityProvider)));
    return true;
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

final predictionProvider = Provider<Prediction>((ref) {
  final s = ref.watch(sessionProvider);
  return CgpaEngine.predict(
    completedCredits: s.completedCredits,
    currentCgpa: s.currentCgpa,
    courses: s.courses,
    university: ref.watch(selectedUniversityProvider),
  );
});
