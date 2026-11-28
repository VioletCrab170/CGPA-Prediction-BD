import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// The university used on first launch.
const String kDefaultUniversityId = 'uiu';

enum RetakeRule {
  /// The new grade replaces the old one; credits are not added again.
  replace,

  /// Both attempts count; the retake adds credits like a new course.
  countBoth,
}

RetakeRule retakeRuleFromName(String? name) =>
    name == 'countBoth' ? RetakeRule.countBoth : RetakeRule.replace;

class GradeBand {
  const GradeBand(this.letter, this.minPercent, this.point);

  factory GradeBand.fromJson(List<dynamic> json) => GradeBand(
    json[0] as String,
    (json[1] as num).toDouble(),
    (json[2] as num).toDouble(),
  );

  final String letter;
  final double minPercent;
  final double point;

  List<Object> toJson() => [letter, minPercent, point];
}

class University {
  const University({
    required this.id,
    required this.name,
    required this.shortName,
    required this.color,
    required this.grades,
    this.retakeRule = RetakeRule.replace,
    this.schemeLabel = 'Custom',
    this.isCustom = false,
    this.verified = false,
    this.colorSource,
    this.basedOn,
  });

  factory University.fromJson(Map<String, dynamic> json) => University(
    id: json['id'] as String,
    name: json['name'] as String,
    shortName: json['short'] as String,
    color: colorFromHex(json['color'] as String) ?? const Color(0xFF006A4E),
    grades: (json['grades'] as List<dynamic>)
        .map((g) => GradeBand.fromJson(g as List<dynamic>))
        .toList(),
    retakeRule: retakeRuleFromName(json['retake'] as String?),
    schemeLabel: json['schemeLabel'] as String? ?? 'Custom',
    isCustom: json['isCustom'] as bool? ?? true,
    verified: json['verified'] as bool? ?? true,
    basedOn: json['basedOn'] as String?,
  );

  final String id;
  final String name;
  final String shortName;
  final Color color;
  final List<GradeBand> grades;
  final RetakeRule retakeRule;
  final String schemeLabel;
  final bool isCustom;

  /// Whether the grading scale was confirmed against an official source.
  final bool verified;

  /// Where the theme color came from ("official", a website, or "approximate").
  final String? colorSource;

  /// For a custom copy: the id of the built-in university it was copied from.
  final String? basedOn;

  double get maxPoint => grades.fold(0, (m, g) => math.max(m, g.point));

  double? pointFor(String letter) {
    for (final g in grades) {
      if (g.letter == letter) return g.point;
    }
    return null;
  }

  bool hasGrade(String letter) => pointFor(letter) != null;

  /// The grade a mark earns: the first band (high to low) whose minimum it meets.
  GradeBand gradeForPercent(double percent) {
    for (final g in grades) {
      if (percent >= g.minPercent - 1e-9) return g;
    }
    return grades.last;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'short': shortName,
    'color': colorToHex(color),
    'grades': grades.map((g) => g.toJson()).toList(),
    'retake': retakeRule.name,
    'schemeLabel': schemeLabel,
    'isCustom': isCustom,
    'verified': verified,
    if (basedOn != null) 'basedOn': basedOn,
  };
}

/// Built-in data shipped in assets/grading.json.
class Catalog {
  const Catalog({required this.schemes, required this.universities});

  factory Catalog.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final schemes = <String, List<GradeBand>>{};
    final labels = <String, String>{};
    (json['schemes'] as Map<String, dynamic>).forEach((key, value) {
      final v = value as Map<String, dynamic>;
      labels[key] = v['label'] as String;
      schemes[key] = (v['grades'] as List<dynamic>)
          .map((g) => GradeBand.fromJson(g as List<dynamic>))
          .toList();
    });
    final universities = (json['universities'] as List<dynamic>).map((u) {
      final m = u as Map<String, dynamic>;
      final scheme = m['scheme'] as String;
      return University(
        id: m['id'] as String,
        name: m['name'] as String,
        shortName: m['short'] as String,
        color: colorFromHex(m['color'] as String) ?? const Color(0xFF006A4E),
        grades: schemes[scheme]!,
        retakeRule: retakeRuleFromName(m['retake'] as String?),
        schemeLabel: labels[scheme]!,
        verified: m['verified'] as bool? ?? false,
        colorSource: m['colorSource'] as String?,
      );
    }).toList();
    return Catalog(schemes: schemes, universities: universities);
  }

  final Map<String, List<GradeBand>> schemes;
  final List<University> universities;
}

class Course {
  const Course({
    required this.id,
    required this.name,
    required this.credits,
    required this.grade,
    this.isRetake = false,
    this.oldGrade = 'F',
  });

  factory Course.fromJson(Map<String, dynamic> json) => Course(
    id: json['id'] as String,
    name: json['name'] as String,
    credits: (json['credits'] as num).toDouble(),
    grade: json['grade'] as String,
    isRetake: json['isRetake'] as bool? ?? false,
    oldGrade: json['oldGrade'] as String? ?? 'F',
  );

  final String id;
  final String name;
  final double credits;
  final String grade;
  final bool isRetake;
  final String oldGrade;

  Course copyWith({
    String? name,
    double? credits,
    String? grade,
    bool? isRetake,
    String? oldGrade,
  }) => Course(
    id: id,
    name: name ?? this.name,
    credits: credits ?? this.credits,
    grade: grade ?? this.grade,
    isRetake: isRetake ?? this.isRetake,
    oldGrade: oldGrade ?? this.oldGrade,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'credits': credits,
    'grade': grade,
    'isRetake': isRetake,
    'oldGrade': oldGrade,
  };
}

final RegExp _hex = RegExp(r'^#?([0-9a-fA-F]{6})$');

Color? colorFromHex(String input) {
  final m = _hex.firstMatch(input.trim());
  if (m == null) return null;
  return Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

String colorToHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
