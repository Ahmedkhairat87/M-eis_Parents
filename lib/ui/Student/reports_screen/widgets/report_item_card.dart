import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/ui/widgets/aurora/academic_components.dart';
import 'report_model.dart';

class ReportItemCard extends StatelessWidget {
  const ReportItemCard({super.key, required this.report, required this.onTap});
  final Report report;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => AcademicEntry(
    title: report.title,
    metadata: report.date,
    icon: Icons.assessment_outlined,
    action: 'communication.open_document'.tr(),
    onTap: report.url.trim().isEmpty ? null : onTap,
  );
}
