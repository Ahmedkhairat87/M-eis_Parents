import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../../core/data/models/student_book_message_model.dart';
import '../../../../core/data/repositories/student_book_repository.dart';
import '../../../../core/managers/strings_manager.dart';
import '../../../widgets/aurora/academic_components.dart';
import '../../../widgets/aurora/academic_scope.dart';

class TeacherMessageCard extends StatefulWidget {
  const TeacherMessageCard({
    super.key,
    required this.message,
    required this.scope,
    required this.repository,
    this.isSent = false,
    required this.onRefresh,
  });
  final StudentBookMessageModel message;
  final AcademicScope scope;
  final StudentBookRepository repository;
  final bool isSent;
  final VoidCallback onRefresh;
  @override
  State<TeacherMessageCard> createState() => _TeacherMessageCardState();
}

class _TeacherMessageCardState extends State<TeacherMessageCard> {
  bool _opening = false, _read = false;
  Future<void> _open() async {
    if (_opening || !widget.scope.valid) return;
    _opening = true;
    final scope = widget.scope;
    final message = widget.message;
    try {
      if (!widget.isSent && !message.isRead && !_read) {
        final success = await widget.repository.markAsRead(
          token: scope.token,
          taSer: message.taSer.toString(),
        );
        if (!mounted || !scope.valid) return;
        if (success) setState(() => _read = true);
        widget.onRefresh();
      }
      if (!mounted || !scope.valid) return;
      await showAcademicSheet(
        context,
        TeacherMessageDetail(message: message, scope: scope),
      );
    } catch (_) {
      if (mounted && scope.valid) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('academic.open_error'.tr())));
      }
    } finally {
      if (mounted) _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => AcademicEntry(
    title: widget.message.subject ?? AppStrings.noMessages.tr(),
    subtitle: [
      widget.message.category,
      widget.message.teacherName,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
    metadata: widget.message.date ?? '',
    preview: widget.message.body ?? '',
    icon: Icons.menu_book_outlined,
    onTap: _open,
    trailing: !widget.isSent && !widget.message.isRead && !_read
        ? Text('communication.unread'.tr())
        : null,
  );
}

class TeacherMessageDetail extends StatelessWidget {
  const TeacherMessageDetail({
    super.key,
    required this.message,
    required this.scope,
  });
  final StudentBookMessageModel message;
  final AcademicScope scope;
  @override
  Widget build(BuildContext context) => AcademicGuard(
    scope: scope,
    invalid: academicInvalid(),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 800),
      child: AcademicReading(
        children: [
          AcademicEntry(
            title: message.subject ?? AppStrings.noMessages.tr(),
            icon: Icons.menu_book_outlined,
            subtitle: [
              message.category,
              message.teacherName,
            ].whereType<String>().join(' · '),
            metadata: message.date ?? '',
          ),
          const SizedBox(height: 20),
          Text(
            message.body ?? '',
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(height: 1.65),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppStrings.close.tr()),
          ),
        ],
      ),
    ),
  );
}
