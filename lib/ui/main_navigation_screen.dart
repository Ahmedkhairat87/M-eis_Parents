import 'widgets/aurora/aurora_shell_context.dart';
import 'widgets/aurora/aurora_responsive_scaffold.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/core/services/push_notification_router.dart';
import 'package:eism/ui/Student/newsletter_screen/newsletter_screen.dart';
import 'package:eism/ui/home_screen/home_screen.dart';
import 'package:eism/ui/massages_screen/massages_screen.dart';
import 'package:eism/ui/profile_screen/profile_screen.dart';
import 'package:eism/ui/under_construction/uc.dart';
import 'package:flutter/material.dart';

class MainNavigationScreen extends StatefulWidget {
  static const routeName = '/MainNavigationScreen';
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    PushNotificationRouter.instance.registerTabSelector(_selectTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PushNotificationRouter.instance.setAppReady();
    });
  }

  void _selectTab(int index) {
    if (mounted && index >= 0 && index < 5) {
      setState(() {
        _selectedIndex = index;
      });
    }
  }

  @override
  void dispose() {
    PushNotificationRouter.instance.unregisterTabSelector(_selectTab);
    super.dispose();
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) => AuroraResponsiveScaffold(
    index: _selectedIndex,
    onSelected: _onItemTapped,
    secondary:
        MediaQuery.of(context).displayFeatures.any((f) => !f.bounds.isEmpty)
        ? AuroraShellContext(onSelected: _onItemTapped)
        : null,
    destinations: [
      AuroraDestination(AppStrings.home.tr(), Icons.home_outlined),
      AuroraDestination(AppStrings.messages.tr(), Icons.message_outlined),
      AuroraDestination(AppStrings.newsletter.tr(), Icons.newspaper_outlined),
      AuroraDestination(AppStrings.cas.tr(), Icons.brush_outlined),
      AuroraDestination(AppStrings.profile.tr(), Icons.person_outline),
    ],
    children: [
      HomeScreen(onSelectTab: _onItemTapped),
      const MassagesScreen(),
      const NewsletterScreen(),
      const UnderConstructionScreen(),
      const ProfileScreen(),
    ],
  );
}
