import 'package:flutter/material.dart';

class ProfileDropdown extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> items;
  final Map<String, String>? labels;
  final ValueChanged<String?> onChanged;
  const ProfileDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.labels,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        style: Theme.of(context).textTheme.bodyLarge,
        initialValue: value,
        isExpanded: true,
        selectedItemBuilder: (context) => items
            .toSet()
            .map(
              (v) => Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(labels?[v] ?? v),
              ),
            )
            .toList(),
        itemHeight: null,
        items: items
            .toSet()
            .map(
              (v) => DropdownMenuItem(
                value: v,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(labels?[v] ?? v),
                ),
              ),
            )
            .toList(),
        onChanged: onChanged,
        decoration: InputDecoration(semanticCounterText: label),
      ),
    ],
  );
}
