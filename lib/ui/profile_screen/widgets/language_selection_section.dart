import 'package:eism/core/managers/strings_manager.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'profile_text_field.dart';

class LanguageSelectionSection extends StatefulWidget {
  final String label;
  final Map<String, bool> languages;
  final TextEditingController otherController;
  const LanguageSelectionSection({
    super.key,
    required this.label,
    required this.languages,
    required this.otherController,
  });
  @override
  State<LanguageSelectionSection> createState() =>
      _LanguageSelectionSectionState();
}

class _LanguageSelectionSectionState extends State<LanguageSelectionSection> {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(widget.label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      for (final lang in widget.languages.keys)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(
            lang.toLowerCase().tr() == lang.toLowerCase()
                ? lang
                : lang.toLowerCase().tr(),
          ),
          value: widget.languages[lang],
          onChanged: (v) => setState(() => widget.languages[lang] = v!),
        ),
      const SizedBox(height: 12),
      ProfileTextField(
        label: AppStrings.otherLanguage.tr(),
        controller: widget.otherController,
      ),
    ],
  );
}
