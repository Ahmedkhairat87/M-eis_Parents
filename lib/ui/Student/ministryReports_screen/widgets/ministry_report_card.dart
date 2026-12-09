import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../../core/data/models/ministry_report_model.dart';
import '../../../../core/managers/strings_manager.dart';
import '../../../widgets/aurora/academic_components.dart';
import '../../../widgets/aurora/aurora_motion.dart';
import '../../../widgets/aurora/communication_components.dart';

class MinistryReportCard extends StatefulWidget {
  const MinistryReportCard({super.key, required this.term});
  final ActiveMinistryTerm term;
  @override
  State<MinistryReportCard> createState() => _MinistryReportCardState();
}

class _MinistryReportCardState extends State<MinistryReportCard> {
  bool _expanded = false;
  @override
  Widget build(BuildContext context) => CommunicationTheme(
    child: Builder(
      builder: (context) {
        final results = widget.term.results
            .expand((r) => r.filteredSubjects)
            .toList();
        final details = !_expanded
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (results.isEmpty) Text(AppStrings.noReports.tr()),
                    for (final result in results)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              result.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${AppStrings.reports.tr()}: ${result.mark}',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (result.comment != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                '${AppStrings.comment.tr()}: ${result.comment}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                            const Divider(),
                          ],
                        ),
                      ),
                  ],
                ),
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AcademicEntry(
              title: widget.term.description,
              icon: Icons.account_balance_outlined,
              metadata: widget.term.results.isEmpty
                  ? ''
                  : widget.term.results.first.AcademicYearName ?? '',
              onTap: () => setState(() => _expanded = !_expanded),
              selected: _expanded,
              trailing: Semantics(
                expanded: _expanded,
                child: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              ),
            ),
            if (AuroraMotion.reduced(context))
              details
            else
              AnimatedSize(
                alignment: Alignment.topCenter,
                curve: AuroraMotion.easing(context),
                duration: AuroraMotion.duration(
                  context,
                  AuroraMotionRole.expand,
                ),
                child: details,
              ),
          ],
        );
      },
    ),
  );
}
