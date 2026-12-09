import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:eism/ui/widgets/aurora/aurora_components.dart';
import 'package:eism/ui/widgets/aurora/aurora_layout.dart';
import 'package:eism/ui/widgets/aurora/communication_account.dart';
import 'package:eism/ui/widgets/aurora/communication_components.dart';
import 'package:eism/core/data/repositories/message_repository.dart';
import 'message_card.dart';
import 'message_model.dart';

Object messageIdentity(Message m) =>
    m.msgSer == null ? m : (m.isSent, '${m.msgSer}', '${m.serNo}');

class MessageList extends StatefulWidget {
  const MessageList({
    super.key,
    required this.messages,
    required this.onLoadMore,
    this.onMessageRead,
    this.repository,
    this.account,
    this.paging = false,
    this.pageError = false,
    this.readIds = const {},
    this.sent = false,
  });
  final List<Message> messages;
  final VoidCallback onLoadMore;
  final ValueChanged<Message>? onMessageRead;
  final MessageRepository? repository;
  final CommunicationAccount? account;
  final bool paging, pageError, sent;
  final Set<Object> readIds;
  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList>
    with AutomaticKeepAliveClientMixin {
  final _scroll = ScrollController();
  @override
  bool get wantKeepAlive => true;
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is ScrollUpdateNotification &&
            n.scrollDelta != null &&
            n.scrollDelta! > 0 &&
            n.metrics.extentAfter < 200 &&
            !widget.pageError) {
          widget.onLoadMore();
        }
        return false;
      },
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        itemCount: widget.messages.length + 2,
        itemBuilder: (context, index) {
          Widget child;
          if (index == 0) {
            child = CommunicationHeader(
              title: (widget.sent ? 'sent' : 'inbox').tr(),
              description:
                  (widget.sent
                          ? 'communication.sent_description'
                          : 'communication.inbox_description')
                      .tr(),
              icon: widget.sent ? Icons.outbox_outlined : Icons.inbox_outlined,
            );
          } else if (index == widget.messages.length + 1) {
            child = Column(
              children: [
                if (widget.messages.isEmpty)
                  AuroraStateView(
                    kind: AuroraStateKind.empty,
                    title: 'communication.no_messages'.tr(),
                    message: 'communication.messages_empty'.tr(),
                  ),
                if (widget.paging)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('communication.loading_more'.tr()),
                  ),
                if (widget.pageError)
                  TextButton.icon(
                    onPressed: widget.onLoadMore,
                    icon: const Icon(Icons.refresh),
                    label: Text('retry'.tr()),
                  ),
              ],
            );
          } else {
            final i = index - 1;
            child = Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _card(i),
            );
          }
          return AuroraContentConstraints(
            maxWidth: 860,
            child: SizedBox(width: double.infinity, child: child),
          );
        },
      ),
    );
  }

  Widget _card(int i) {
    final message = widget.messages[i];
    return MessageCard(
      key: ValueKey((messageIdentity(message), i)),
      message: message,
      repository: widget.repository,
      account: widget.account,
      readOverride: widget.readIds.contains(messageIdentity(message)),
      onRead: () => widget.onMessageRead?.call(message),
    );
  }
}
