import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/ui/widgets/aurora/academic_components.dart';
import 'bulletin_model.dart';

class BulletinItemCard extends StatelessWidget {
  const BulletinItemCard({
    super.key,
    required this.bulletin,
    required this.onTap,
    this.compactRow = false,
  });
  final Bulletin bulletin;
  final VoidCallback onTap;
  final bool compactRow;
  @override
  Widget build(BuildContext context) {
    final action = 'communication.open_document'.tr();
    final open = bulletin.url.trim().isEmpty ? null : onTap;
    return AcademicEntry(
      title: bulletin.title,
      metadata: bulletin.date,
      icon: Icons.description_outlined,
      action: action,
      onTap: open,
      compactRow: compactRow,
    );
  }
}
