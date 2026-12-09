import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:eism/core/data/repositories/message_repository.dart';
import 'package:eism/ui/widgets/aurora/communication_account.dart';
import 'package:eism/ui/widgets/aurora/communication_components.dart';
import 'message_detail_dialog.dart';
import 'message_model.dart';

class MessageCard extends StatefulWidget {
  const MessageCard({
    super.key,
    required this.message,
    this.onRead,
    this.repository,
    this.account,
    this.readOverride = false,
  });
  final Message message;
  final VoidCallback? onRead;
  final MessageRepository? repository;
  final CommunicationAccount? account;
  final bool readOverride;
  @override
  State<MessageCard> createState() => _MessageCardState();
}

class _MessageCardState extends State<MessageCard> {
  bool _read = false, _open = false;
  @override
  void initState() {
    super.initState();
    _read = widget.message.isRead;
  }

  @override
  void didUpdateWidget(MessageCard old) {
    super.didUpdateWidget(old);
    if (old.message != widget.message) _read = widget.message.isRead;
  }

  Future<void> _details() async {
    if (_open || widget.account?.valid == false) return;
    _open = true;
    final account = widget.account ?? await CommunicationAccount.capture();
    if (!mounted || !account.valid) {
      _open = false;
      return;
    }
    try {
      final result = await showCommunicationDetail<bool>(
        context: context,
        builder: (_) => MessageDetailDialog(
          message: widget.message,
          repository: widget.repository,
          account: account,
        ),
      );
      if (mounted &&
          account.valid &&
          result == true &&
          !_read &&
          !widget.readOverride &&
          !widget.message.isSent) {
        setState(() => _read = true);
        widget.onRead?.call();
      }
    } finally {
      _open = false;
    }
  }

  @override
  Widget build(BuildContext context) => CommunicationEntry(
    title: widget.message.subject,
    sender: widget.message.sender,
    preview: widget.message.body,
    metadata: DateFormat.yMMMd(
      Localizations.localeOf(context).toString(),
    ).format(widget.message.date),
    icon: widget.message.isSent ? Icons.outbox_outlined : Icons.mail_outline,
    unread: !widget.message.isSent && !_read && !widget.readOverride,
    onTap: _details,
  );
}
