import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/ui/widgets/aurora/academic_components.dart';
import 'weekly_plan_model.dart';

class PlanDetailsCard extends StatelessWidget {
  const PlanDetailsCard({
    super.key,
    required this.selectedPlan,
    required this.onViewPlan,
    this.selected = false,
  });
  final WeeklyPlan selectedPlan;
  final VoidCallback onViewPlan;
  final bool selected;
  @override
  Widget build(BuildContext context) => AcademicEntry(
    title:
        selectedPlan.weekDescription ??
        '${'week'.tr()} ${selectedPlan.weekNumber}',
    metadata: [
      selectedPlan.startDate,
      selectedPlan.endDate,
    ].where((s) => s.isNotEmpty).join(' – '),
    icon: Icons.date_range_outlined,
    onTap: onViewPlan,
    action: 'view_plan'.tr(),
    selected: selected,
  );
}
