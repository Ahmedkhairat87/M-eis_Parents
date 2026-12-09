import 'package:eism/core/app_style.dart';
import 'package:eism/ui/massages_screen/widgets/message_model.dart';
import 'package:eism/ui/widgets/attachment_viewer_screen.dart';
import 'package:eism/ui/widgets/in_app_web_view_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/ui/widgets/aurora/communication_account.dart';
import 'package:eism/ui/widgets/aurora/communication_components.dart';
import 'package:eism/ui/widgets/aurora/aurora_components.dart';

import 'package:eism/core/data/api/api_client.dart';
import 'package:eism/core/data/repositories/message_repository.dart';

class MessageDetailDialog extends StatefulWidget {
  final Message message;
  const MessageDetailDialog({
    super.key,
    required this.message,
    this.repository,
    this.account,
  });
  final MessageRepository? repository;
  final CommunicationAccount? account;

  @override
  State<MessageDetailDialog> createState() => _MessageDetailDialogState();
}

class _MessageDetailDialogState extends State<MessageDetailDialog> {
  late final MessageRepository _messageRepository =
      widget.repository ?? MessageRepository(ApiClient());
  CommunicationAccount? _account;
  bool _failed = false, _loaded = false;
  final _scroll = ScrollController();
  bool _isLoading = true;
  Map<String, dynamic>? _details;
  final List<TapGestureRecognizer> _gestureRecognizers = [];

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _disposeGestureRecognizers();
    super.dispose();
  }

  void _disposeGestureRecognizers() {
    for (final recognizer in _gestureRecognizers) {
      recognizer.dispose();
    }
    _gestureRecognizers.clear();
  }

  Future<void> _fetchDetails() async {
    final account = widget.account ?? await CommunicationAccount.capture();
    if (!mounted) return;
    _account = account;
    if (!account.valid || widget.message.msgSer == null) {
      setState(() => _isLoading = false);
      return;
    }
    try {
      final data = await _messageRepository.getMessageDetails(
        account.token,
        widget.message.msgSer.toString(),
        widget.message.serNo.toString(),
      );
      if (!mounted) return;
      setState(() {
        if (account.valid) {
          _details = data;
          _loaded = true;
        }
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _failed = true;
        });
      }
    }
  }

  String _normalizeUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.toLowerCase().startsWith('www.')) {
      return 'https://$trimmed';
    }
    return trimmed;
  }

  void _openWebLink(String url) {
    if (url.isEmpty || _account?.valid != true) return;
    final finalUrl = _normalizeUrl(url);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => InAppWebViewScreen(url: finalUrl),
      ),
    );
  }

  Widget _buildMessageBodyWithLinks(
    String text,
    TextStyle defaultStyle,
    bool isDark,
  ) {
    _disposeGestureRecognizers();

    if (text.trim().isEmpty) {
      return Text('communication.no_content'.tr(), style: defaultStyle);
    }

    final RegExp urlRegex = RegExp(
      r'((?:https?:\/\/|www\.)[^\s<>{}\[\]]+)',
      caseSensitive: false,
    );

    final linkStyle = defaultStyle.copyWith(
      color: isDark ? const Color(0xFF64B5F6) : AppStyle.primaryBlue,
      decoration: TextDecoration.underline,
      fontWeight: FontWeight.w500,
    );

    final List<InlineSpan> spans = [];
    int lastMatchEnd = 0;

    for (final match in urlRegex.allMatches(text)) {
      final String rawMatch = match.group(0)!;
      final int matchStart = match.start;

      if (matchStart > lastMatchEnd) {
        spans.add(
          TextSpan(
            text: text.substring(lastMatchEnd, matchStart),
            style: defaultStyle,
          ),
        );
      }

      String url = rawMatch;
      String trailingPunctuation = '';

      final punctuationRegex = RegExp(r'[.,;:!?\)\],،؟۔]+$');
      final pMatch = punctuationRegex.firstMatch(rawMatch);
      if (pMatch != null) {
        trailingPunctuation = pMatch.group(0)!;
        url = rawMatch.substring(
          0,
          rawMatch.length - trailingPunctuation.length,
        );
      }

      if (url.isNotEmpty) {
        final String finalUrl = url;
        final recognizer = TapGestureRecognizer()
          ..onTap = () => _openWebLink(finalUrl);
        _gestureRecognizers.add(recognizer);

        spans.add(
          TextSpan(text: finalUrl, style: linkStyle, recognizer: recognizer),
        );
      }

      if (trailingPunctuation.isNotEmpty) {
        spans.add(TextSpan(text: trailingPunctuation, style: defaultStyle));
      }

      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      spans.add(
        TextSpan(text: text.substring(lastMatchEnd), style: defaultStyle),
      );
    }

    return SelectableText.rich(TextSpan(children: spans), style: defaultStyle);
  }

  void _openAttachment(String fileName, String fileUrl) {
    if (fileUrl.isEmpty || _account?.valid != true) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            AttachmentViewerScreen(title: fileName, url: fileUrl),
      ),
    );
  }

  IconData _getAttachmentIcon(String fileName, String fileUrl) {
    final ext =
        (fileName.contains('.')
                ? fileName.split('.').last
                : fileUrl.split('.').last)
            .toLowerCase();
    if (ext == 'pdf') return Icons.picture_as_pdf_rounded;
    if (['mp4', 'mov', 'm4v', 'webm', 'avi', 'mkv'].contains(ext)) {
      return Icons.video_library_rounded;
    }
    if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext)) {
      return Icons.image_rounded;
    }
    if (['doc', 'docx', 'xls', 'xlsx', 'csv', 'ppt', 'pptx'].contains(ext)) {
      return Icons.description_rounded;
    }
    return Icons.insert_drive_file_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // According to your sample, the data is inside 'msgDetails'
    final Map<String, dynamic> msgDetails = _details?['msgDetails'] ?? {};
    final String subject = msgDetails['note_subject'] ?? widget.message.subject;
    String body = (msgDetails['note_body'] ?? widget.message.body).toString();
    final List<dynamic> attachments = msgDetails['msgAttach'] ?? [];

    // Basic HTML cleaning
    body = body
        .replaceAll('<br/>', '\n')
        .replaceAll('<br>', '\n')
        .replaceAll('<br />', '\n')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'<[^>]*>'), '');

    return CommunicationTheme(
      child: Builder(
        builder: (context) => Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 20,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: CommunicationGuard(
              account: _account ?? widget.account,
              invalid: communicationInvalid(),
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isLoading)
                      AuroraStateView(
                        kind: AuroraStateKind.loading,
                        title: 'communication.loading'.tr(),
                        message: 'communication.opening_message'.tr(),
                      )
                    else ...[
                      Text(
                        subject,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.message.sender,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        DateFormat.yMMMd(
                          Localizations.localeOf(context).toString(),
                        ).add_jm().format(widget.message.date),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                      if (_failed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            'communication.detail_error'.tr(),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                          ),
                        ),
                      _buildMessageBodyWithLinks(
                        body.trim(),
                        Theme.of(context).textTheme.bodyLarge!,
                        isDark,
                      ),
                      if (attachments.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          'attachments'.tr(),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        for (final att in attachments)
                          if (att is Map)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: OutlinedButton.icon(
                                onPressed:
                                    (att['note_fileLink'] ?? '')
                                        .toString()
                                        .isEmpty
                                    ? null
                                    : () => _openAttachment(
                                        (att['note_file'] ?? 'File').toString(),
                                        att['note_fileLink'].toString(),
                                      ),
                                icon: Icon(
                                  _getAttachmentIcon(
                                    (att['note_file'] ?? 'File').toString(),
                                    (att['note_fileLink'] ?? '').toString(),
                                  ),
                                ),
                                label: Text(
                                  (att['note_file'] ?? 'File').toString(),
                                ),
                              ),
                            ),
                      ],
                    ],
                    const SizedBox(height: 20),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => Navigator.pop(
                          context,
                          _loaded && _account?.valid == true,
                        ),
                        child: Text('communication.close'.tr()),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
