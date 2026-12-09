import 'package:provider/provider.dart';
import 'package:eism/core/providers/student_provider.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:eism/core/data/api/api_client.dart';
import 'package:eism/core/data/repositories/message_repository.dart';
import 'package:eism/core/managers/strings_manager.dart';
import '../widgets/app_drawer.dart';
import 'package:eism/ui/widgets/aurora/aurora_components.dart';
import 'package:eism/ui/widgets/aurora/aurora_motion.dart';
import 'package:eism/ui/widgets/aurora/communication_account.dart';
import 'package:eism/ui/widgets/aurora/communication_components.dart';
import 'widgets/compose_message_sheet.dart';
import 'widgets/message_list.dart';
import 'widgets/message_model.dart';

class MassagesScreen extends StatefulWidget {
  static const routeName = '/MassagesScreen';
  const MassagesScreen({super.key, this.repository});
  final MessageRepository? repository;
  @override
  State<MassagesScreen> createState() => _MassagesScreenState();
}

class _MassagesScreenState extends State<MassagesScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _tabs = TabController(length: 2, vsync: this);
  late final _repository = widget.repository ?? MessageRepository(ApiClient());
  CommunicationAccount? _account;
  List<Message> _inbox = [], _sent = [];
  final Set<Object> _read = {};
  bool _loading = true, _error = false, _composeOpen = false;
  final _paging = [false, false],
      _ended = [false, false],
      _pageError = [false, false];
  int _generation = 0, _unread = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _account?.valid != true) {
      _fetch();
    }
  }

  Future<void> _fetch() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = false;
      _paging.fillRange(0, 2, false);
      _ended.fillRange(0, 2, false);
      _pageError.fillRange(0, 2, false);
    });
    final account = await CommunicationAccount.capture();
    if (!mounted || generation != _generation) return;
    if (_account?.token != account.token ||
        _account?.username != account.username) {
      _inbox = [];
      _sent = [];
      _read.clear();
      _unread = 0;
    }
    _account = account;
    if (!account.valid) {
      setState(() => _loading = false);
      return;
    }
    try {
      final data = await _repository.getMessages(account.token);
      if (!mounted || generation != _generation) return;
      if (!account.valid) {
        setState(() {
          _inbox = [];
          _sent = [];
          _loading = false;
        });
        return;
      }
      List<Message> parse(dynamic raw, {bool sent = false}) => raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map((e) => Message.fromJson(e, isSent: sent))
                .toList()
          : [];
      setState(() {
        _inbox = parse(data['Data1'] ?? data['data']);
        _sent = parse(data['Data2'], sent: true);
        _unread = int.tryParse('${data['UnReadedCount'] ?? 0}') ?? 0;
        _read.clear();
        _loading = false;
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  Future<void> _more(int index) async {
    final account = _account;
    if (account == null ||
        !account.valid ||
        _loading ||
        _paging[index] ||
        _ended[index]) {
      return;
    }
    final generation = _generation;
    setState(() {
      _paging[index] = true;
      _pageError[index] = false;
    });
    try {
      final list = index == 0 ? _inbox : _sent;
      final data = index == 0
          ? await _repository.loadMoreInbox(account.token, list.length)
          : await _repository.loadMoreSent(account.token, list.length);
      if (!mounted || generation != _generation || !account.valid) return;
      final raw = data['Data1'];
      final more = raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map((e) => Message.fromJson(e, isSent: index == 1))
                .toList()
          : <Message>[];
      setState(() {
        list.addAll(more);
        _ended[index] = more.isEmpty;
      });
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _pageError[index] = true);
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _paging[index] = false);
      }
    }
  }

  Future<void> _compose() async {
    final account = _account;
    if (_composeOpen || account?.valid != true) return;
    _composeOpen = true;
    try {
      final result = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        sheetAnimationStyle: AuroraMotion.modal(context),
        builder: (_) =>
            ComposeMessageSheet(repository: _repository, account: account),
      );
      if (mounted && account!.valid && result == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.messageSentSuccessfully.tr())),
        );
        await _fetch();
      }
    } finally {
      _composeOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<StudentProvider>();
    return CommunicationFrame(
      title: AppStrings.coordinatorMessages.tr(),
      drawer: const AppDrawer(),
      actions: [
        if (_unread > 0 && _account?.valid == true)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: Badge(
                label: Text('$_unread'),
                child: const Icon(Icons.mark_email_unread_outlined),
              ),
            ),
          ),
      ],
      floatingActionButton: _account?.valid == true
          ? FloatingActionButton(
              tooltip: AppStrings.composeToCoordinator.tr(),
              onPressed: _compose,
              child: const Icon(Icons.edit_outlined),
            )
          : null,
      body: CommunicationGuard(
        account: _account,
        invalid: communicationInvalid(),
        child: Column(
          children: [
            TabBar(
              controller: _tabs,
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: [
                Tab(
                  height: MediaQuery.textScalerOf(context).scale(14) + 32,
                  text: AppStrings.inbox.tr(),
                ),
                Tab(
                  height: MediaQuery.textScalerOf(context).scale(14) + 32,
                  text: AppStrings.sent.tr(),
                ),
              ],
            ),
            Expanded(
              child: _loading
                  ? CommunicationState(
                      kind: AuroraStateKind.loading,
                      title: 'communication.loading'.tr(),
                    )
                  : _error
                  ? CommunicationState(
                      kind: AuroraStateKind.error,
                      title: 'load_error'.tr(),
                      onRetry: _fetch,
                    )
                  : TabBarView(
                      controller: _tabs,
                      children: [
                        for (var i = 0; i < 2; i++)
                          RefreshIndicator(
                            onRefresh: _fetch,
                            child: MessageList(
                              key: PageStorageKey('messages-$i'),
                              messages: i == 0 ? _inbox : _sent,
                              repository: _repository,
                              account: _account,
                              onLoadMore: () => _more(i),
                              paging: _paging[i],
                              pageError: _pageError[i],
                              readIds: _read,
                              onMessageRead: (message) {
                                if (_account?.valid != true) return;
                                if (_read.add(messageIdentity(message)) &&
                                    _unread > 0) {
                                  setState(() => _unread--);
                                }
                              },
                              sent: i == 1,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
