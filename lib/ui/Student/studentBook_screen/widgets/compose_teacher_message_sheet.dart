import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../../core/data/models/student_book_message_model.dart';
import '../../../../core/data/repositories/student_book_repository.dart';
import '../../../../core/managers/strings_manager.dart';
import '../../../widgets/aurora/academic_components.dart';
import '../../../widgets/aurora/academic_scope.dart';

class ComposeTeacherMessageSheet extends StatefulWidget {
  const ComposeTeacherMessageSheet({
    super.key,
    required this.repository,
    required this.scope,
  });
  final StudentBookRepository repository;
  final AcademicScope scope;
  @override
  State<ComposeTeacherMessageSheet> createState() =>
      _ComposeTeacherMessageSheetState();
}

class _ComposeTeacherMessageSheetState
    extends State<ComposeTeacherMessageSheet> {
  List<StudentBookSubjectModel> _subjects = [];
  int? _selected;
  final _subject = TextEditingController(), _body = TextEditingController();
  bool _loading = true, _error = false, _sending = false;
  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    if (!widget.scope.valid) return;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final subjects = await widget.repository.getSubjects(
        token: widget.scope.token,
        studentId: widget.scope.studentId.toString(),
      );
      if (!mounted || !widget.scope.valid) return;
      setState(() {
        _subjects = subjects;
        _loading = false;
      });
    } catch (_) {
      if (mounted && widget.scope.valid) {
        setState(() {
          _error = true;
          _loading = false;
        });
      }
    }
  }

  Future<void> _send() async {
    if (_sending || !widget.scope.valid) return;
    if (_selected == null || _subject.text.isEmpty || _body.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('academic.fill_fields'.tr())));
      return;
    }
    setState(() => _sending = true);
    try {
      final success = await widget.repository.sendMessage(
        token: widget.scope.token,
        studentId: widget.scope.studentId.toString(),
        matNo: _subjects[_selected!].id ?? '',
        subject: _subject.text,
        body: _body.text,
      );
      if (!mounted || !widget.scope.valid) return;
      if (success) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(content: Text(AppStrings.messageSentToTeacher.tr())),
        );
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('academic.send_error'.tr())));
      }
    } catch (_) {
      if (mounted && widget.scope.valid) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('academic.send_error'.tr())));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AcademicGuard(
    scope: widget.scope,
    invalid: academicInvalid(),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: AcademicReading(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppStrings.composeToTeacher.tr(),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: AppStrings.close.tr(),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_loading || _error || _subjects.isEmpty)
              AcademicStatus(
                loading: _loading,
                error: _error,
                empty: 'academic.no_subjects'.tr(),
                retry: _prepare,
              )
            else ...[
              DropdownButtonFormField<int>(
                style: Theme.of(context).textTheme.bodyLarge,
                initialValue: _selected,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppStrings.selectSubject.tr(),
                ),
                items: [
                  for (final (index, subject) in _subjects.indexed)
                    DropdownMenuItem(
                      value: index,
                      child: Text(
                        '${index + 1}. ${subject.name ?? ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _sending
                    ? null
                    : (value) => setState(() => _selected = value),
              ),
              if (_selected != null) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _subject,
                  enabled: !_sending,
                  decoration: InputDecoration(
                    labelText: AppStrings.emailSubject.tr(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _body,
                  enabled: !_sending,
                  minLines: 4,
                  maxLines: null,
                  decoration: InputDecoration(
                    labelText: AppStrings.body.tr(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _sending ? null : _send,
                  child: Text(
                    _sending
                        ? 'academic.sending'.tr()
                        : AppStrings.sendMessage.tr(),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    ),
  );
}
