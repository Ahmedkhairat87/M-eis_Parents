import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../../core/data/models/student_book_message_model.dart';
import '../../../../core/data/repositories/student_book_repository.dart';
import '../../../../core/managers/strings_manager.dart';
import '../../../widgets/aurora/academic_components.dart';
import '../../../widgets/aurora/academic_scope.dart';
import 'teacher_message_card.dart';

class TeacherMessageList extends StatelessWidget {
  const TeacherMessageList({
    super.key,
    required this.messages,
    required this.scope,
    required this.repository,
    this.isSentTab = false,
    required this.onRefresh,
  });
  final List<StudentBookMessageModel> messages;
  final AcademicScope scope;
  final StudentBookRepository repository;
  final bool isSentTab;
  final VoidCallback onRefresh;
  @override
  Widget build(BuildContext context) => messages.isEmpty
      ? AcademicStatus(
          loading: false,
          error: false,
          empty: AppStrings.noMessages.tr(),
          retry: onRefresh,
        )
      : AcademicCollection(
          studentName: scope.studentName,
          grid: false,
          children: [
            for (final (index, message) in messages.indexed)
              TeacherMessageCard(
                key: ValueKey(
                  '${scope.accountId}:${scope.username}:${scope.studentId}:$isSentTab:${message.taSer}:$index',
                ),
                message: message,
                scope: scope,
                repository: repository,
                isSent: isSentTab,
                onRefresh: onRefresh,
              ),
          ],
        );
}
