import 'package:cgpa_predictor_bd/core/university_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const good = [
    GradeRowInput('A', 80, 4),
    GradeRowInput('B', 60, 3),
    GradeRowInput('F', 0, 0),
  ];

  List<String> run({
    String name = 'Green University',
    String short = 'GUB',
    String hex = '#2E7D32',
    List<GradeRowInput> rows = good,
  }) => validateUniversity(name: name, shortName: short, hex: hex, rows: rows);

  test('a valid university has no errors', () => expect(run(), isEmpty));

  test('name, short name and color are required', () {
    final e = run(name: ' ', short: '', hex: 'orange');
    expect(e, contains("Add the university's full name."));
    expect(e.any((m) => m.startsWith('Add a short name')), isTrue);
    expect(e.any((m) => m.startsWith('Color must be')), isTrue);
  });

  test('hex without # is accepted', () => expect(run(hex: 'F68B1F'), isEmpty));

  test('minimums must go down', () {
    final e = run(
      rows: const [
        GradeRowInput('A', 80, 4),
        GradeRowInput('B', 85, 3),
        GradeRowInput('F', 0, 0),
      ],
    );
    expect(e, contains('Row 2: minimum must be lower than row 1.'));
  });

  test('points cannot go up', () {
    final e = run(
      rows: const [
        GradeRowInput('A', 80, 3),
        GradeRowInput('B', 60, 3.5),
        GradeRowInput('F', 0, 0),
      ],
    );
    expect(e, contains("Row 2: grade point can't be higher than row 1."));
  });

  test('duplicate and empty letters', () {
    final e = run(
      rows: const [
        GradeRowInput('A', 80, 4),
        GradeRowInput('A', 60, 3),
        GradeRowInput('', 0, 0),
      ],
    );
    expect(e, contains('Row 2: "A" is used twice.'));
    expect(e, contains('Row 3: letter is empty.'));
  });

  test('last row must start at 0', () {
    final e = run(
      rows: const [GradeRowInput('A', 80, 4), GradeRowInput('F', 40, 0)],
    );
    expect(e, contains("Last row's minimum should be 0 (the failing grade)."));
  });

  test('needs two rows', () {
    expect(
      run(rows: const [GradeRowInput('A', 0, 4)]).first,
      startsWith('Add at least two grades'),
    );
  });
}
