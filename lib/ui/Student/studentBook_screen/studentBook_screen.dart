import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../core/data/api/api_client.dart';
import '../../../core/data/models/student_book_message_model.dart';
import '../../../core/data/repositories/student_book_repository.dart';
import '../../../core/managers/strings_manager.dart';
import '../../widgets/aurora/academic_components.dart';
import '../../widgets/aurora/academic_scope.dart';
import 'widgets/teacher_message_list.dart';
import 'widgets/compose_teacher_message_sheet.dart';

class StudentbookScreen extends StatefulWidget {
  static const routeName = '/StudentbookScreen';
  const StudentbookScreen({super.key, this.repository});
  final StudentBookRepository? repository;
  @override
  State<StudentbookScreen> createState() => _StudentbookScreenState();
}

class _StudentbookScreenState extends State<StudentbookScreen>
    with SingleTickerProviderStateMixin {
  late final _repository =
      widget.repository ?? StudentBookRepository(ApiClient());
  late final _tabs = TabController(length: 2, vsync: this);
  bool _composing = false;
  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _compose(
    AcademicScope scope,
    Future<void> Function() refresh,
  ) async {
    if (_composing || !scope.valid) return;
    _composing = true;
    await showAcademicSheet(
      context,
      ComposeTeacherMessageSheet(repository: _repository, scope: scope),
    );
    if (!mounted) return;
    _composing = false;
    if (scope.valid) await refresh();
  }

  @override
  Widget build(BuildContext context) =>
      AcademicData<Map<String, List<StudentBookMessageModel>>>(
        load: (scope) => _repository.getMessages(
          token: scope.token,
          studentId: scope.studentId.toString(),
        ),
        builder: (context, scope, data, loading, error, refresh) =>
            AcademicFrame(
              title: AppStrings.studentBook.tr(),
              scope: scope,
              onRefresh: refresh,
              floatingActionButton: scope?.valid != true
                  ? null
                  : FloatingActionButton(
                      tooltip: AppStrings.composeToTeacher.tr(),
                      onPressed: () => _compose(scope!, refresh),
                      child: const Icon(Icons.edit_outlined),
                    ),
              body: Column(
                children: [
                  TabBar(
                    controller: _tabs,
                    indicatorSize: TabBarIndicatorSize.tab,
                    tabs: [
                      Tab(text: AppStrings.inbox.tr()),
                      Tab(text: AppStrings.sent.tr()),
                    ],
                  ),
                  Expanded(
                    child: data == null || error
                        ? AcademicStatus(
                            loading: loading,
                            error: error,
                            empty: AppStrings.noMessages.tr(),
                            retry: refresh,
                          )
                        : TabBarView(
                            controller: _tabs,
                            children: [
                              TeacherMessageList(
                                messages: data['inbox'] ?? [],
                                scope: scope!,
                                repository: _repository,
                                onRefresh: refresh,
                              ),
                              TeacherMessageList(
                                messages: data['sent'] ?? [],
                                scope: scope,
                                repository: _repository,
                                isSentTab: true,
                                onRefresh: refresh,
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
      );
}
