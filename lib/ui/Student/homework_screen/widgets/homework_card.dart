import 'package:flutter/material.dart';
import 'package:eism/ui/widgets/aurora/academic_components.dart';
import '../../../../core/data/models/homework_model.dart';

class HomeworkCard extends StatelessWidget {
  const HomeworkCard({
    super.key,
    required this.homework,
    required this.onViewDetails,
  });
  final HomeworkModel homework;
  final VoidCallback onViewDetails;
  @override
  Widget build(BuildContext context) => AcademicEntry(
    title: homework.subject ?? '',
    subtitle: homework.subtopic ?? '',
    metadata: homework.date ?? '',
    preview: homework.body ?? '',
    icon: Icons.assignment_outlined,
    onTap: onViewDetails,
    trailing: homework.hasAttachment
        ? const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Icon(Icons.attach_file_rounded),
          )
        : null,
  );
}
