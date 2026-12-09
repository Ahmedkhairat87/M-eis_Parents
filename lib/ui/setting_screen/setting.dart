import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../core/data/api/api_client.dart';
import '../../core/data/repositories/parent_repository.dart';
import '../../core/managers/strings_manager.dart';
import '../../core/providers/theme_provider.dart';
import '../../core/liquid_glass_config.dart';
import '../widgets/aurora/account_components.dart';
import '../widgets/aurora/aurora_layout.dart';
import 'appearance_screen.dart';
import 'privacy_security_screen.dart';
import 'password_dialog.dart';

class SettingScreen extends StatefulWidget {
  static const routeName = '/SettingScreen';
  const SettingScreen({super.key, this.parentRepository});
  final ParentRepository? parentRepository;
  @override
  State<SettingScreen> createState() => _SettingScreenState();
}

class _SettingScreenState extends State<SettingScreen> {
  late final _version = PackageInfo.fromPlatform();
  bool _opening = false;
  Future<void> _password() async {
    if (_opening) return;
    _opening = true;
    final repository = widget.parentRepository ?? ParentRepository(ApiClient());
    try {
      await showAccountDialog<void>(
        context,
        PasswordDialog(repository: repository),
      );
    } finally {
      _opening = false;
      if (widget.parentRepository == null) repository.dispose();
    }
  }

  Future<void> _language() async {
    if (_opening) return;
    _opening = true;
    try {
      await showAccountDialog<void>(context, const AccountLanguageDialog());
    } finally {
      _opening = false;
    }
  }

  Widget _row(
    String title,
    IconData icon, {
    String? subtitle,
    VoidCallback? onTap,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: onTap == null ? null : const Icon(Icons.chevron_right),
    onTap: onTap,
  );
  Future<void> _optics(ThemeProvider theme, LiquidGlassConfig value) async {
    try {
      await theme.updateGlassConfig(value);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('account.preference_error'.tr())),
        );
      }
    }
  }

  Widget _slider(
    String label,
    double value,
    double max,
    ValueChanged<double> change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      Slider(
        value: value.clamp(0, max),
        max: max,
        label: '${(value / max * 100).round()}%',
        onChanged: change,
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final c = theme.glassConfig;
    final mode = switch (theme.themeMode) {
      ThemeMode.system => AppStrings.systemDefault,
      ThemeMode.light => AppStrings.lightMode,
      ThemeMode.dark => AppStrings.darkMode,
    };
    return AccountFrame(
      title: AppStrings.settings.tr(),
      body: AccountReading(
        child: AuroraAdaptiveGrid(
          minWidth: 360,
          gap: 24,
          children: [
            AccountSection(
              title: 'account.preferences'.tr(),
              icon: Icons.tune,
              child: Column(
                children: [
                  _row(
                    AppStrings.language.tr(),
                    Icons.language,
                    subtitle:
                        (context.locale.languageCode == 'ar'
                                ? AppStrings.arabic
                                : AppStrings.english)
                            .tr(),
                    onTap: _language,
                  ),
                  const Divider(),
                  _row(
                    AppStrings.appearance.tr(),
                    Icons.palette_outlined,
                    subtitle:
                        'Aurora ${theme.visualTheme.name[0].toUpperCase()}${theme.visualTheme.name.substring(1)} · ${mode.tr()}',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const AppearanceScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AccountSection(
              title: 'account.account'.tr(),
              icon: Icons.person_outline,
              child: Column(
                children: [
                  _row(
                    AppStrings.changePassword.tr(),
                    Icons.lock_outline,
                    onTap: _password,
                  ),
                  const Divider(),
                  _row(
                    AppStrings.privacySecurity.tr(),
                    Icons.privacy_tip_outlined,
                    onTap: () => Navigator.pushNamed(
                      context,
                      PrivacySecurityScreen.routeName,
                    ),
                  ),
                  const Divider(),
                  FutureBuilder<PackageInfo>(
                    future: _version,
                    builder: (context, snapshot) => _row(
                      AppStrings.aboutApp.tr(),
                      Icons.info_outline,
                      subtitle: snapshot.hasData
                          ? 'v${snapshot.data!.version}'
                          : (snapshot.hasError
                                    ? 'account.unavailable'
                                    : 'account.loading')
                                .tr(),
                    ),
                  ),
                ],
              ),
            ),
            AccountSection(
              title: AppStrings.enableEthereal.tr(),
              icon: Icons.auto_awesome_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(AppStrings.enableEthereal.tr()),
                    value: c.isEnabled,
                    onChanged: (v) => _optics(theme, c.copyWith(isEnabled: v)),
                  ),
                  if (c.isEnabled) ...[
                    const Divider(),
                    Text(
                      AppStrings.visualFidelity.tr(),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in LiquidFidelity.values)
                          ChoiceChip(
                            label: Text(
                              [
                                AppStrings.standard,
                                AppStrings.high,
                                AppStrings.ultra,
                              ][f.index].tr(),
                            ),
                            selected: c.fidelity == f,
                            onSelected: (_) =>
                                _optics(theme, c.copyWith(fidelity: f)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _slider(
                      AppStrings.frostingAmount.tr(),
                      c.frostAmount,
                      1,
                      (v) => _optics(theme, c.copyWith(frostAmount: v)),
                    ),
                    _slider(
                      AppStrings.animationSpeed.tr(),
                      c.animationSpeed,
                      2,
                      (v) => _optics(theme, c.copyWith(animationSpeed: v)),
                    ),
                    _slider(
                      AppStrings.breathingIntensity.tr(),
                      c.breathingScale - 1,
                      .5,
                      (v) => _optics(theme, c.copyWith(breathingScale: 1 + v)),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AccountLanguageDialog extends StatelessWidget {
  const AccountLanguageDialog({super.key});
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        AppStrings.language.tr(),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 16),
      for (final language in ['en', 'ar'])
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            (language == 'en' ? AppStrings.english : AppStrings.arabic).tr(),
          ),
          selected: context.locale.languageCode == language,
          trailing: context.locale.languageCode == language
              ? const Icon(Icons.check)
              : null,
          onTap: () {
            context.setLocale(Locale(language));
            Navigator.pop(context);
          },
        ),
    ],
  );
}
