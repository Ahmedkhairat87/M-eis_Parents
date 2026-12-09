import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/data/api/api_client.dart';
import '../../../core/data/repositories/parent_repository.dart';
import '../../../core/managers/strings_manager.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/aurora/aurora_components.dart';
import '../../widgets/aurora/aurora_layout.dart';
import '../../widgets/aurora/aurora_motion.dart';
import '../../widgets/aurora/communication_account.dart';
import '../../widgets/aurora/communication_components.dart';
import 'pdf_viewer_screen.dart';
import 'widgets/newsletter_model.dart';
import 'widgets/newsletter_tile.dart';

class NewsletterScreen extends StatefulWidget {
  static const routeName = '/NewsletterScreen';
  const NewsletterScreen({super.key, this.repository});
  final ParentRepository? repository;
  @override
  State<NewsletterScreen> createState() => _NewsletterScreenState();
}

class _NewsletterScreenState extends State<NewsletterScreen>
    with WidgetsBindingObserver {
  late final _repository = widget.repository ?? ParentRepository(ApiClient());
  final _scroll = ScrollController();
  CommunicationAccount? _account;
  List<Newsletter> _items = [];
  bool _loading = true, _failed = false, _opening = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    if (widget.repository == null) _repository.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _account?.valid != true) _fetch();
  }

  Future<void> _fetch() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final account = await CommunicationAccount.capture();
    if (!mounted || generation != _generation) return;
    _account = account;
    if (!account.valid) {
      setState(() {
        _loading = false;
        _items = [];
      });
      return;
    }
    try {
      final items = await _repository.getNewsletters(account.token);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = account.valid ? items : [];
        _loading = false;
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    }
  }

  Future<void> _open(Newsletter item) async {
    if (_opening || _account?.valid != true || item.pdfUrl.isEmpty) return;
    _opening = true;
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfViewerScreen(title: item.title, url: item.pdfUrl),
        ),
      );
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => CommunicationFrame(
    title: AppStrings.schoolNewsletters.tr(),
    drawer: const AppDrawer(),
    actions: [
      IconButton(
        tooltip: 'communication.refresh'.tr(),
        onPressed: _loading ? null : _fetch,
        icon: const Icon(Icons.refresh),
      ),
    ],
    body: CommunicationGuard(
      account: _account,
      invalid: communicationInvalid(),
      child: _loading
          ? CommunicationState(
              kind: AuroraStateKind.loading,
              title: 'communication.loading'.tr(),
            )
          : _failed
          ? CommunicationState(
              kind: AuroraStateKind.error,
              title: 'load_error'.tr(),
              onRetry: _fetch,
            )
          : RefreshIndicator(
              onRefresh: _fetch,
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  AuroraContentConstraints(
                    maxWidth: 960,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CommunicationHeader(
                          title: AppStrings.schoolNewsletters.tr(),
                          description: 'communication.news_description'.tr(),
                          icon: Icons.newspaper_outlined,
                        ),
                        if (_items.isEmpty)
                          AuroraStateView(
                            kind: AuroraStateKind.empty,
                            title: AppStrings.noNewsletters.tr(),
                            message: 'communication.news_empty'.tr(),
                          ),
                        AuroraAdaptiveGrid(
                          minWidth: 340,
                          children: [
                            for (final (i, item) in _items.indexed)
                              AuroraEntrance(
                                key: ValueKey((item.pdfUrl, i)),
                                child: NewsletterTile(
                                  newsletter: item,
                                  onTap: () => _open(item),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    ),
  );
}
