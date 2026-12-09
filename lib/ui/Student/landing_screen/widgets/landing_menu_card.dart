import 'package:flutter/material.dart';
import '../../../../core/theme/aurora_theme.dart';
import '../../../widgets/aurora/aurora_components.dart';

class LandingMenuCard extends StatelessWidget {
  const LandingMenuCard({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    this.description = '',
    this.ordinal,
  });
  final String title, description;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? ordinal;
  @override
  Widget build(BuildContext context) {
    final design = AuroraDesign.of(context);
    final editorial = design.identity == AuroraVisualTheme.editorial;
    return Semantics(
      button: true,
      child: AuroraCard(
        onTap: onTap,
        padding: EdgeInsets.symmetric(
          horizontal: editorial ? 16 : 12,
          vertical: editorial ? 16 : 14,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (!editorial) ...[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.14),
                ),
                child: Icon(icon, size: 22, color: color),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                description,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
