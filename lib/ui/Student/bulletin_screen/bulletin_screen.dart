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
import 'widgets/bulletin_model.dart';
import 'widgets/bulletin_item_card.dart';

class BulletinScreen extends StatelessWidget {
  static const routeName = '/BulletinScreen';
  const BulletinScreen({super.key, this.repository});
  final StudentRepository? repository;
  @override
  Widget build(BuildContext context) => AcademicData<List<Bulletin>>(
    load: (scope) async {
      final response = await (repository ?? StudentRepository(ApiClient()))
          .getStudentLinks(
            token: scope.token,
            stdID: scope.studentId.toString(),
          );
      return (response['Data'] as List? ?? [])
          .where((item) => item['sublink_desc_e'] == 'Bulletin')
          .map(
            (item) => Bulletin(
              title: item['sublink_desc_e'] ?? 'Bulletin',
              date: '',
              url: item['sublink_urlname_e'] ?? '',
            ),
          )
          .toList();
    },
    builder: (context, scope, items, loading, error, refresh) => AcademicFrame(
      title: AppStrings.schoolBulletins.tr(),
      scope: scope,
      onRefresh: refresh,
      body: error || items == null || items.isEmpty
          ? AcademicStatus(
              loading: loading,
              error: error,
              empty: AppStrings.noBulletins.tr(),
              retry: refresh,
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final rows =
                    constraints.maxWidth >= 600 &&
                    MediaQuery.textScalerOf(context).scale(16) <= 25.6;
                return AcademicCollection(
                  grid: !rows,
                  maxWidth: rows ? 760 : 1120,
                  studentName: scope!.studentName,
                  children: [
                    for (final item in items)
                      BulletinItemCard(
                        bulletin: item,
                        compactRow: rows,
                        onTap: () {
                          if (!scope.valid) return;
                          openAcademicPage(
                            context,
                            scope,
                            AcademicGuard(
                              scope: scope,
                              invalid: AcademicFrame(
                                title: AppStrings.schoolBulletins.tr(),
                                body: academicInvalid(),
                              ),
                              child: BulletinWebView(bulletin: item),
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
            ),
    ),
  );
}

class BulletinWebView extends StatefulWidget {
  final Bulletin bulletin;
  const BulletinWebView({super.key, required this.bulletin});

  @override
  State<BulletinWebView> createState() => _BulletinWebViewState();
}

class _BulletinWebViewState extends State<BulletinWebView> {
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
      ..loadRequest(Uri.parse(widget.bulletin.url));
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: GlassAppBar(
        title: Text(widget.bulletin.title, style: TextStyle(fontSize: 14.sp)),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
