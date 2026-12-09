import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/ui/widgets/aurora/academic_components.dart';
import 'package:eism/core/data/api/api_client.dart';
import 'package:eism/core/data/models/homework_model.dart';
import 'package:eism/core/data/repositories/homework_repository.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/ui/widgets/aurora/academic_scope.dart';
import 'widgets/homework_card.dart';
import 'homework_details_screen.dart';

class HomeworkScreen extends StatelessWidget {
  static const routeName = '/HomeworkScreen';
  const HomeworkScreen({super.key, this.repository});
  final HomeworkRepository? repository;
  @override
  Widget build(BuildContext context) => AcademicData<List<HomeworkModel>>(
    load: (scope) => (repository ?? HomeworkRepository(ApiClient()))
        .getHomework(token: scope.token, studentId: scope.studentId.toString()),
    builder: (context, scope, items, loading, error, refresh) => AcademicFrame(
      title: AppStrings.homework.tr(),
      scope: scope,
      onRefresh: refresh,
      body: error || items == null || items.isEmpty
          ? AcademicStatus(
              loading: loading,
              error: error,
              empty: AppStrings.noHomework.tr(),
              retry: refresh,
            )
          : AcademicCollection(
              studentName: scope!.studentName,
              children: [
                for (final item in items)
                  HomeworkCard(
                    homework: item,
                    onViewDetails: () {
                      if (!scope.valid) return;
                      openAcademicPage(
                        context,
                        scope,
                        HomeworkDetailsScreen(
                          homework: item,
                          repository: repository,
                          scope: scope,
                        ),
                      );
                    },
                  ),
              ],
            ),
    ),
  );
}
