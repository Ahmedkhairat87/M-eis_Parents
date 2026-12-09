import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:eism/core/data/api/api_client.dart';
import 'package:eism/core/data/repositories/message_repository.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/ui/widgets/aurora/aurora_components.dart';
import 'package:eism/ui/widgets/aurora/communication_account.dart';
import 'package:eism/ui/widgets/aurora/communication_components.dart';

class ComposeMessageSheet extends StatefulWidget {
  const ComposeMessageSheet({super.key, this.repository, this.account});
  final MessageRepository? repository;
  final CommunicationAccount? account;
  @override
  State<ComposeMessageSheet> createState() => _ComposeMessageSheetState();
}

class _ComposeMessageSheetState extends State<ComposeMessageSheet> {
  late final _repository = widget.repository ?? MessageRepository(ApiClient());
  CommunicationAccount? _account;
  final _subject = TextEditingController(), _body = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _recipients = [], _students = [];
  int? _recipient, _student;
  PlatformFile? _attachment;
  bool _loading = true, _failed = false, _sending = false, _picking = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    final account = widget.account ?? await CommunicationAccount.capture();
    if (!mounted) return;
    _account = account;
    if (!account.valid) {
      setState(() => _loading = false);
      return;
    }
    try {
      final data = await _repository.prepareNewMessage(account.token);
      if (!mounted) return;
      setState(() {
        if (account.valid) {
          _recipients = (data['toTypes'] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .where((e) => ['2', '3'].contains('${e['serNo']}'))
              .toList();
          _students = (data['forStudents'] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .toList();
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _pick() async {
    if (_picking ||
        _sending ||
        _attachment != null ||
        _account?.valid != true) {
      return;
    }
    _picking = true;
    try {
      final result = await FilePicker.platform.pickFiles(allowMultiple: false);
      if (mounted && _account?.valid == true && result != null) {
        setState(() => _attachment = result.files.first);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'communication.file_error'.tr());
    } finally {
      _picking = false;
    }
  }

  Future<void> _send() async {
    final account = _account;
    if (_sending || account?.valid != true) return;
    if (_recipient == null ||
        _student == null ||
        _subject.text.isEmpty ||
        _body.text.isEmpty) {
      setState(() => _error = 'communication.required_fields'.tr());
      return;
    }
    final recipient = _recipients[_recipient!], student = _students[_student!];
    final grade = int.tryParse('${student['gradeID']}'),
        toType = int.tryParse('${recipient['serNo']}');
    if (grade == null || toType == null) {
      setState(() => _error = 'communication.unavailable_recipient'.tr());
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      MultipartFile? file;
      if (_attachment != null) {
        if (_attachment!.path == null) {
          throw StateError('Unavailable attachment');
        }
        file = await MultipartFile.fromFile(
          _attachment!.path!,
          filename: _attachment!.name,
        );
      }
      if (!mounted || !account!.valid) return;
      final success = await _repository.sendMessage(
        token: account.token,
        gradeID: grade,
        toType: toType,
        subject: _subject.text,
        body: _body.text,
        file: file,
      );
      if (!mounted || !account.valid) return;
      if (success) {
        Navigator.pop(context, true);
      } else {
        setState(() => _error = 'communication.send_failed'.tr());
      }
    } catch (_) {
      if (mounted && account!.valid) {
        setState(() => _error = 'communication.send_failed'.tr());
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => CommunicationTheme(
    child: Builder(
      builder: (context) => Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: CommunicationGuard(
              account: _account ?? widget.account,
              invalid: communicationInvalid(),
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppStrings.composeToCoordinator.tr(),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'communication.close'.tr(),
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (_loading)
                      AuroraStateView(
                        kind: AuroraStateKind.loading,
                        title: 'communication.loading'.tr(),
                        message: 'communication.preparing'.tr(),
                      )
                    else if (_failed)
                      AuroraStateView(
                        kind: AuroraStateKind.error,
                        title: 'load_error'.tr(),
                        message: 'communication.try_reopen'.tr(),
                      )
                    else ...[
                      DropdownButtonFormField<int>(
                        style: Theme.of(context).textTheme.bodyLarge,
                        key: const ValueKey('compose-recipient'),
                        initialValue: _recipient,
                        isExpanded: true,
                        itemHeight: null,
                        decoration: InputDecoration(
                          labelText: AppStrings.coordinatorProgram.tr(),
                        ),
                        items: [
                          for (var i = 0; i < _recipients.length; i++)
                            DropdownMenuItem(
                              value: i,
                              child: Text(
                                '${_recipients[i]['EnDesc'] ?? ''}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _sending
                            ? null
                            : (v) => setState(() => _recipient = v),
                      ),
                      if (_recipient != null) ...[
                        const SizedBox(height: 20),
                        DropdownButtonFormField<int>(
                          style: Theme.of(context).textTheme.bodyLarge,
                          key: const ValueKey('compose-student'),
                          initialValue: _student,
                          isExpanded: true,
                          itemHeight: null,
                          decoration: InputDecoration(
                            labelText: AppStrings.aboutStudent.tr(),
                          ),
                          items: [
                            for (var i = 0; i < _students.length; i++)
                              DropdownMenuItem(
                                value: i,
                                child: Text(
                                  '${i + 1} · ${_students[i]['std_firstname'] ?? ''}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: _sending
                              ? null
                              : (v) => setState(() => _student = v),
                        ),
                      ],
                      if (_student != null) ...[
                        const SizedBox(height: 20),
                        TextField(
                          key: const ValueKey('compose-subject'),
                          controller: _subject,
                          enabled: !_sending,
                          decoration: InputDecoration(
                            labelText: AppStrings.subject.tr(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          key: const ValueKey('compose-body'),
                          controller: _body,
                          enabled: !_sending,
                          minLines: 4,
                          maxLines: 8,
                          decoration: InputDecoration(
                            labelText: AppStrings.body.tr(),
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${AppStrings.attachments.tr()} (${_attachment == null ? 0 : 1}/1)',
                            ),
                            TextButton.icon(
                              onPressed: _attachment == null && !_sending
                                  ? _pick
                                  : null,
                              icon: const Icon(Icons.attach_file),
                              label: Text(AppStrings.addFile.tr()),
                            ),
                          ],
                        ),
                        if (_attachment != null)
                          InputChip(
                            label: Text(_attachment!.name),
                            onDeleted: _sending
                                ? null
                                : () => setState(() => _attachment = null),
                          ),
                        const SizedBox(height: 20),
                        AuroraButton(
                          key: const ValueKey('compose-send'),
                          label: AppStrings.sendMessage.tr(),
                          busy: _sending,
                          busyLabel: 'communication.sending'.tr(),
                          onPressed: _send,
                        ),
                      ],
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
