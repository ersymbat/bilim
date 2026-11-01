import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/features/assignments/tasks_screen.dart';
import 'package:home_learn/models/assignment.dart';

Assignment _assignment(
  String id,
  DateTime due, [
  AssignmentStatus status = AssignmentStatus.pending,
]) => Assignment(
  id: id,
  subject: 'Алгебра',
  title: id,
  description: '',
  dueDate: due,
  status: status,
  iconType: 'math',
);

void main() {
  final today = DateTime(2026, 10, 23);
  final assignments = [
    _assignment('a', DateTime(2026, 10, 23), AssignmentStatus.submitted),
    _assignment('b', DateTime(2026, 10, 23)),
    _assignment('c', DateTime(2026, 10, 24)),
    _assignment('d', DateTime(2026, 10, 25)),
    _assignment('e', DateTime(2026, 11, 25)),
  ];

  test('filters assignments by day, week, review, and all', () {
    expect(
      filterAssignments(assignments, AssignmentFilter.today, today),
      hasLength(2),
    );
    expect(
      filterAssignments(assignments, AssignmentFilter.week, today),
      hasLength(4),
    );
    expect(
      filterAssignments(assignments, AssignmentFilter.review, today).single.id,
      'a',
    );
    expect(
      filterAssignments(assignments, AssignmentFilter.all, today),
      hasLength(5),
    );
  });

  test('open assignment past its due date is shown as overdue', () {
    expect(
      _assignment('x', DateTime(2026, 10, 22)).statusAt(today),
      AssignmentStatus.overdue,
    );
    expect(
      _assignment('x', DateTime(2026, 10, 23)).statusAt(today),
      AssignmentStatus.pending,
    );
    expect(
      _assignment(
        'x',
        DateTime(2026, 10, 22),
        AssignmentStatus.submitted,
      ).statusAt(today),
      AssignmentStatus.submitted,
    );
  });
}
