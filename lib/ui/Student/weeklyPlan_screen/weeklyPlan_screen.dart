import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:eism/core/data/api/api_client.dart';
import 'package:eism/core/data/models/weekly_plan_model.dart';
import 'package:eism/core/data/repositories/weekly_plan_repository.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/ui/widgets/aurora/academic_components.dart';
import 'package:eism/ui/widgets/aurora/academic_scope.dart';
import 'widgets/plan_details_card.dart';
import 'widgets/weekly_plan_model.dart';

class WeeklyPlanScreen extends StatefulWidget {
  static const routeName = '/WeeklyPlanScreen';
  const WeeklyPlanScreen({super.key, this.repository});
  final WeeklyPlanRepository? repository;
  @override
  State<WeeklyPlanScreen> createState() => _WeeklyPlanScreenState();
}

class _WeeklyPlanScreenState extends State<WeeklyPlanScreen> {
  late final _repository =
      widget.repository ?? WeeklyPlanRepository(ApiClient());
  WeeklyPlanWeekModel? _selected;
  AcademicScope? _pendingScope;
  bool _opening = false;
  Future<void> _open(AcademicScope scope, WeeklyPlanWeekModel week) async {
    if (!scope.valid || (_opening && _pendingScope?.valid == true)) return;
    setState(() {
      _opening = true;
      _selected = week;
      _pendingScope = scope;
    });
    try {
      final url = await _repository.getViewWeeklyPlanUrl(
        token: scope.token,
        studentId: scope.studentId.toString(),
        weekNo: week.weekNo.toString(),
      );
      if (!mounted || !scope.valid) return;
      if (url == null || url.isEmpty) throw StateError('Missing redirect');
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AcademicGuard(
            scope: scope,
            invalid: AcademicFrame(
              title: AppStrings.weeklyPlan.tr(),
              body: academicInvalid(),
            ),
            child: WeeklyPlanWebView(url: url, weekNo: week.weekNo ?? 0),
          ),
        ),
      );
    } catch (_) {
      if (mounted && scope.valid) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('academic.open_error'.tr())));
      }
    } finally {
      if (mounted && identical(_pendingScope, scope)) {
        setState(() => _opening = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AcademicData<List<WeeklyPlanWeekModel>>(
    load: (scope) => _repository.getWeeklyPlanWeeks(
      token: scope.token,
      studentId: scope.studentId.toString(),
    ),
    builder: (context, scope, items, loading, error, refresh) => AcademicFrame(
      title: AppStrings.weeklyPlan.tr(),
      scope: scope,
      onRefresh: refresh,
      body: items == null || error || items.isEmpty
          ? AcademicStatus(
              loading: loading,
              error: error,
              empty: AppStrings.noReports.tr(),
              retry: refresh,
            )
          : AcademicCollection(
              studentName: scope!.studentName,
              grid: false,
              children: [
                for (final week in items)
                  PlanDetailsCard(
                    selectedPlan: WeeklyPlan(
                      weekNumber: week.weekNo ?? 0,
                      weekDescription: week.description,
                      startDate: week.startDate ?? '',
                      endDate: week.endDate ?? '',
                      url: '',
                    ),
                    selected:
                        identical(_selected, week) &&
                        _pendingScope?.same(scope) == true,
                    onViewPlan: () => _open(scope, week),
                  ),
              ],
            ),
    ),
  );
}

class WeeklyPlanWebView extends StatefulWidget {
  final String url;
  final int weekNo;
  const WeeklyPlanWebView({super.key, required this.url, required this.weekNo});

  @override
  State<WeeklyPlanWebView> createState() => _WeeklyPlanWebViewState();
}

class _WeeklyPlanWebViewState extends State<WeeklyPlanWebView> {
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
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return AcademicFrame(
      title:
          '${AppStrings.week.tr()} ${widget.weekNo} ${AppStrings.weeklyPlan.tr()}',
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
