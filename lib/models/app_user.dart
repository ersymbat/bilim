/// Жүйеде дәл үш рөл бар. Әкімші мен сынып жетекшісі — бір рөл,
/// оқушы мен ата-ана — бір рөл және бір аккаунт.
enum UserRole {
  admin,
  teacher,
  student;

  String get label => switch (this) {
    admin => 'Әкімші',
    teacher => 'Мұғалім',
    student => 'Оқушы',
  };

  String get apiValue => name.toUpperCase();

  static UserRole fromApi(String value) =>
      UserRole.values.firstWhere((role) => role.apiValue == value);
}

class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.role,
    this.teacherId,
    this.studentId,
    this.avatarPath,
  });

  final String id;
  final String fullName;
  final String phone;
  final UserRole role;
  final String? teacherId;
  final String? studentId;
  final String? avatarPath;

  /// Серверде оқушы мен мұғалімнің идентификаторы аккаунт идентификаторымен бірдей.
  factory AppUser.fromApi(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final role = UserRole.fromApi(json['role'] as String);
    return AppUser(
      id: id,
      fullName: json['fullName'] as String,
      phone: json['phone'] as String,
      role: role,
      teacherId: role == UserRole.teacher ? id : null,
      studentId: role == UserRole.student ? id : null,
      avatarPath: json['avatarUrl'] as String?,
    );
  }
}

/// Бір телефон нөміріндегі профиль: әкімші, мұғалім немесе оқушы.
/// Құпия сөз бәріне ортақ, ал құқықты профиль береді.
class ProfileOption {
  const ProfileOption({
    required this.id,
    required this.role,
    required this.fullName,
    this.avatarPath,
  });

  final String id;
  final UserRole role;
  final String fullName;
  final String? avatarPath;

  factory ProfileOption.fromApi(Map<String, dynamic> json) => ProfileOption(
    id: json['id'] as String,
    role: UserRole.fromApi(json['role'] as String),
    fullName: json['fullName'] as String,
    avatarPath: json['avatarUrl'] as String?,
  );

  static List<ProfileOption> listFrom(Object? data) => [
    for (final item in data as List<dynamic>? ?? const [])
      ProfileOption.fromApi(item as Map<String, dynamic>),
  ];
}
