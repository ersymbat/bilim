class ParentMeeting {
  const ParentMeeting({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.startTime,
    required this.location,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final DateTime date;
  final String startTime;
  final String location;
  final DateTime createdAt;
}
