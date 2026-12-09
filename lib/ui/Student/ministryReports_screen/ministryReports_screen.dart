import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/ui/widgets/aurora/academic_components.dart';
import 'package:eism/core/data/api/api_client.dart';
import 'package:eism/core/data/models/ministry_report_model.dart';
import 'package:eism/core/data/repositories/ministry_report_repository.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/ui/widgets/aurora/academic_scope.dart';
import 'widgets/ministry_report_card.dart';

class MinistryreportsScreen extends StatelessWidget {
  static const routeName = '/MinistryreportsScreen';
  const MinistryreportsScreen({super.key, this.repository});
  final MinistryReportRepository? repository;
  @override
  Widget build(BuildContext context) => AcademicData<List<ActiveMinistryTerm>>(
    load: (scope) async =>
        (await (repository ?? MinistryReportRepository(ApiClient()))
                .getMinistryReports(
                  token: scope.token,
                  studentId: scope.studentId.toString(),
                ))
            ?.activeTerms ??
        [],
    builder: (context, scope, items, loading, error, refresh) => AcademicFrame(
      title: AppStrings.ministryReports.tr(),
      scope: scope,
      onRefresh: refresh,
      body: error || items == null || items.isEmpty
          ? AcademicStatus(
              loading: loading,
              error: error,
              empty: AppStrings.noReports.tr(),
              retry: refresh,
            )
          : AcademicCollection(
              studentName: scope!.studentName,
              children: [
                for (final (index, item) in items.indexed)
                  MinistryReportCard(
                    key: ValueKey(
                      '${scope.accountId}:${scope.studentId}:$index',
                    ),
                    term: item,
                  ),
              ],
            ),
    ),
  );
}
