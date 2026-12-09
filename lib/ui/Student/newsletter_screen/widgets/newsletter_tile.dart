import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:eism/ui/widgets/aurora/communication_components.dart';
import 'newsletter_model.dart';

class NewsletterTile extends StatelessWidget {
  const NewsletterTile({
    super.key,
    required this.newsletter,
    required this.onTap,
  });
  final Newsletter newsletter;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => CommunicationEntry(
    title: newsletter.title,
    metadata: newsletter.title == newsletter.date
        ? 'communication.school_publication'.tr()
        : newsletter.date,
    icon: Icons.description_outlined,
    actionLabel:
        (newsletter.pdfUrl.isEmpty
                ? 'communication.document_unavailable'
                : 'communication.open_document')
            .tr(),
    onTap: newsletter.pdfUrl.isEmpty ? null : onTap,
  );
}
