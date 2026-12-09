import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/ui/widgets/aurora/academic_components.dart';
import 'package:eism/core/data/api/api_client.dart';
import 'package:eism/core/data/repositories/student_repository.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/ui/widgets/aurora/academic_scope.dart';
import 'package:eism/ui/widgets/glass/glass_scaffold.dart';
import 'package:eism/ui/widgets/glass/glass_app_bar.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'widgets/report_model.dart';
import 'widgets/report_item_card.dart';

class ReportsScreen extends StatelessWidget {
  static const routeName = '/ReportsScreen';
  const ReportsScreen({super.key, this.repository});
  final StudentRepository? repository;
  @override
  Widget build(BuildContext context) => AcademicData<List<Report>>(
    load: (scope) async {
      final response = await (repository ?? StudentRepository(ApiClient()))
          .getStudentLinks(
            token: scope.token,
            stdID: scope.studentId.toString(),
          );
      return (response['Data'] as List? ?? [])
          .where((item) => item['sublink_desc_e'] == 'Report')
          .map(
            (item) => Report(
              title: item['sublink_desc_e'] ?? 'Report',
              date: '',
              url: item['sublink_urlname_e'] ?? '',
            ),
          )
          .toList();
    },
    builder: (context, scope, items, loading, error, refresh) => AcademicFrame(
      title: AppStrings.reports.tr(),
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
                for (final item in items)
                  ReportItemCard(
                    report: item,
                    onTap: () {
                      if (!scope.valid) return;
                      openAcademicPage(
                        context,
                        scope,
                        AcademicGuard(
                          scope: scope,
                          invalid: AcademicFrame(
                            title: AppStrings.reports.tr(),
                            body: academicInvalid(),
                          ),
                          child: ReportWebView(report: item),
                        ),
                      );
                    },
                  ),
              ],
            ),
    ),
  );
}

class ReportWebView extends StatefulWidget {
  final Report report;
  const ReportWebView({super.key, required this.report});

  @override
  State<ReportWebView> createState() => _ReportWebViewState();
}

class _ReportWebViewState extends State<ReportWebView> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            setState(() => _isLoading = true);
          },
          onPageFinished: (String url) {
            setState(() => _isLoading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.report.url));
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: GlassAppBar(
        title: Text(
          widget.report.title,
          style: TextStyle(fontSize: 14.sp),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(),
            ),
        ],
      ),
    );
  }
}
