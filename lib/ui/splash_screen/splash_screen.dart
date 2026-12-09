import 'package:easy_localization/easy_localization.dart';
import 'package:eism/core/providers/theme_provider.dart';
import 'package:eism/ui/login_screen/login_screen.dart';
import 'package:eism/ui/main_navigation_screen.dart';
import 'package:eism/ui/widgets/aurora/aurora_brand.dart';
import 'package:eism/ui/widgets/aurora/aurora_layout.dart';
import 'package:eism/ui/widgets/aurora/aurora_motion.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SplashScreen extends StatefulWidget {
  static const routeName = '/SplashScreen';
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _continue();
    });
  }

  Future<void> _continue() async {
    await context.read<ThemeProvider>().initialized;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final token = prefs.getString('auth_token');
    Navigator.pushReplacementNamed(
      context,
      token != null && token.isNotEmpty
          ? MainNavigationScreen.routeName
          : LoginScreen.routeName,
    );
  }

  @override
  Widget build(BuildContext context) => const AuroraSplashView();
}

/// The launch presentation is separate from the one-time session handoff.
class AuroraSplashView extends StatelessWidget {
  const AuroraSplashView({super.key});
  @override
  Widget build(BuildContext context) => AuroraDisplayFeaturePane(
    primary: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: AuroraContentConstraints(
              maxWidth: 560,
              child: AuroraEntrance(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuroraWelcome(
                      title: 'aurora.login_hero'.tr(),
                      description: 'aurora.school_connection'.tr(),
                    ),
                    const SizedBox(height: 24),
                    Semantics(
                      liveRegion: true,
                      child: Text('aurora.opening_portal'.tr()),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
