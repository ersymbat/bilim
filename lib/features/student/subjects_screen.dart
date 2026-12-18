import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/school_structure.dart';
import '../../repositories/school_repository.dart';
import '../../services/auth_session.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/subject_icon.dart';

class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  late Future<List<StudentSubject>> _subjects = _load();

  Future<List<StudentSubject>> _load() {
    final id = AuthSession.current?.studentId;
    return id == null
        ? Future.value(const <StudentSubject>[])
        : SchoolRepository().getSubjectsForStudent(id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<List<StudentSubject>>(
        future: _subjects,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() {
                _subjects = _load();
              }),
            );
          }
          if (!snapshot.hasData) return const LoadingView();
          final subjects = snapshot.data!;
          return Padding(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppHeader(title: 'Пәндер'),
                const SizedBox(height: 14),
                Expanded(
                  child: subjects.isEmpty
                      ? const EmptyView(
                          icon: Icons.menu_book_outlined,
                          message: 'Пәндер әлі тағайындалмаған',
                          hint: 'Әкімші мұғалімді сіздің сыныбыңызға тағайындағанда, пәндер осында шығады.',
                        )
                      : ListView.separated(
                          itemCount: subjects.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = subjects[index];
                            return AppCard(
                              onTap: () => Navigator.pushNamed(
                                context,
                                AppRoutes.teacher,
                                arguments: item.teacherId,
                              ),
                              child: Row(
                                children: [
                                  SubjectIcon(
                                    type: iconTypeForSubject(item.subject),
                                    subject: item.subject,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.subject,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        Text(item.teacherName),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
