import 'package:eism/core/providers/parent_provider.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/ui/login_screen/login_screen.dart';
import 'package:eism/ui/setting_screen/setting.dart';
import 'package:eism/ui/main_navigation_screen.dart';
import 'package:eism/core/services/push_notification_router.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/aurora_theme.dart';

enum DrawerContext { parent, student }

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, this.contextRole = DrawerContext.parent});
  final DrawerContext contextRole;
  void _sendEmail(BuildContext context, String email) async {
    final Uri emailLaunchUri = Uri.parse('mailto:$email');
    try {
      bool launched = await launchUrl(
        emailLaunchUri,
        mode: LaunchMode.externalNonBrowserApplication,
      );
      if (!launched) {
        launched = await launchUrl(emailLaunchUri);
      }
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No email app found to send email to $email.'),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening email client: $e')),
        );
      }
    }
  }

  void _showLogoutDialog(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(AppStrings.logout.tr()),
      content: Text(AppStrings.logoutConfirm.tr()),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: Text(AppStrings.cancel.tr()),
        ),
        TextButton(
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove('auth_token');
            await prefs.remove('saved_username');
            await prefs.remove('saved_password');
            if (dialog.mounted) {
              Navigator.pushNamedAndRemoveUntil(
                dialog,
                LoginScreen.routeName,
                (route) => false,
              );
            }
            PushNotificationRouter.instance.onLogout();
          },
          child: Text(AppStrings.logout.tr()),
        ),
      ],
    ),
  );
  void _showContactUsNotice(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(AppStrings.contactNoticeTitle.tr()),
      content: Text(AppStrings.contactNoticePoints.tr()),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(dialog);
            _sendEmail(context, 'contact@m-eis.com');
          },
          child: Text(AppStrings.proceed.tr()),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final parent = context.watch<ParentProvider>().parentData;
    final name = context.locale.languageCode == 'ar'
        ? parent?.fatherFullnameA
        : parent?.fatherFullname;
    final d = AuroraDesign.of(context);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final role = contextRole == DrawerContext.parent
        ? AppStrings.parentHome.tr()
        : AppStrings.studentDashboard.tr();
    final menuItems = <Widget>[
      if (contextRole == DrawerContext.student)
        _tile(
          context,
          Icons.home_work_outlined,
          AppStrings.returnToParent.tr(),
          () {
            Navigator.pop(context);
            Navigator.pushNamedAndRemoveUntil(
              context,
              MainNavigationScreen.routeName,
              (route) => false,
            );
          },
          accent: const Color(0xFF2B7AC9),
        ),
      _tile(
        context,
        Icons.settings_outlined,
        AppStrings.settings.tr(),
        () {
          Navigator.pop(context);
          Navigator.pushNamed(context, SettingScreen.routeName);
        },
        accent: colors.primary,
      ),
      _tile(
        context,
        Icons.support_agent_outlined,
        AppStrings.appSupport.tr(),
        () => _sendEmail(context, 'app@m-eis.com'),
        accent: const Color(0xFF0D9488),
      ),
      _tile(
        context,
        Icons.contact_mail_outlined,
        AppStrings.contactUs.tr(),
        () => _showContactUsNotice(context),
        accent: const Color(0xFF4F46E5),
      ),
    ];

    return Drawer(
      width: MediaQuery.sizeOf(context).width.clamp(0, 320),
      backgroundColor: d.canvas,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(d.radius),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.topStart,
                      end: AlignmentDirectional.bottomEnd,
                      colors: [
                        d.hero,
                        Color.lerp(d.hero, d.accent, 0.38)!,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: d.hero.withValues(alpha: 0.18),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      PositionedDirectional(
                        end: -20,
                        top: -22,
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Image.asset(
                                'assets/images/logo.png',
                                width: 34,
                                height: 34,
                                semanticLabel: 'app_title'.tr(),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      role,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.titleSmall?.copyWith(
                                        color: d.onHero,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (name != null && name.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.bodySmall?.copyWith(
                                        color: d.onHero.withValues(alpha: 0.88),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    Material(
                      color: colors.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(d.radius),
                        side: BorderSide(
                          color: colors.outlineVariant.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < menuItems.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 1,
                                indent: 52,
                                color: colors.outlineVariant.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            menuItems[i],
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Material(
                color: colors.error.withValues(alpha: 0.1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: colors.error.withValues(alpha: 0.35),
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _showLogoutDialog(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.error,
                          ),
                          child: const Icon(
                            Icons.logout_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            AppStrings.logout.tr(),
                            style: text.bodyMedium?.copyWith(
                              color: colors.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: colors.error,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    IconData icon,
    String title,
    VoidCallback onTap, {
    required Color accent,
  }) => ListTile(
    dense: true,
    visualDensity: VisualDensity.compact,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    leading: Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: accent.withValues(alpha: 0.12),
      ),
      child: Icon(icon, size: 17, color: accent),
    ),
    title: Text(
      title,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    ),
    trailing: Icon(
      Icons.chevron_right_rounded,
      size: 18,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    onTap: onTap,
  );
}
