import 'package:flutter/material.dart';

class ProfileTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool enabled;
  final TextInputType? keyboardType;
  final String? hint;
  const ProfileTextField({
    super.key,
    required this.label,
    required this.controller,
    this.enabled = true,
    this.keyboardType,
    this.hint,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      Semantics(
        label: label,
        child: TextFormField(
          controller: controller,
          enabled: enabled,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          keyboardType: keyboardType,
          textInputAction: TextInputAction.next,
          scrollPadding: const EdgeInsets.all(32),
          decoration: InputDecoration(hintText: hint, hintMaxLines: 3),
        ),
      ),
    ],
  );
}
