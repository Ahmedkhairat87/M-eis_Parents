import 'package:eism/core/managers/auth_session_manager.dart';
import 'package:eism/core/providers/parent_provider.dart';
import 'package:eism/core/providers/student_provider.dart';
// ... rest of imports
import 'package:eism/core/providers/theme_provider.dart';
import 'package:eism/ui/Student/bulletin_screen/bulletin_screen.dart';
import 'package:eism/ui/Student/homework_screen/homework_screen.dart';
import 'package:eism/ui/Student/landing_screen/landing_screen.dart';
import 'package:eism/ui/Student/ministryReports_screen/ministryReports_screen.dart';
import 'package:eism/ui/Student/newsletter_screen/newsletter_screen.dart';
import 'package:eism/ui/Student/reports_screen/reports_screen.dart';
import 'package:eism/ui/Student/studentBook_screen/studentBook_screen.dart';
import 'package:eism/ui/Student/weeklyPlan_screen/weeklyPlan_screen.dart';
import 'package:eism/ui/cas_screen/cas_screen.dart';
import 'package:eism/ui/home_screen/home_screen.dart';
import 'package:eism/ui/main_navigation_screen.dart';
import 'package:eism/ui/login_screen/login_screen.dart';
import 'package:eism/ui/massages_screen/massages_screen.dart';
import 'package:eism/ui/notification_center_screen/notification_center_screen.dart';
import 'package:eism/ui/profile_screen/profile_screen.dart';
import 'package:eism/ui/setting_screen/privacy_security_screen.dart';
import 'package:eism/ui/setting_screen/setting.dart';
import 'package:eism/ui/splash_screen/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:eism/core/services/notification_service.dart';

import 'core/theme/aurora_theme.dart';
import 'ui/widgets/aurora/aurora_motion.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Notification Service (which initializes Firebase)
  try {
    await NotificationService().initialize().timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        debugPrint('[main] NotificationService.initialize() timed out');
      },
    );
  } catch (e) {
    debugPrint('[main] NotificationService init failed: $e');
  }

  debugPrint('[main] Initializing EasyLocalization...');
  await EasyLocalization.ensureInitialized();
  debugPrint('[main] Calling runApp...');

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => StudentProvider()),
          ChangeNotifierProvider(create: (_) => ParentProvider()),
        ],
        child: const AuroraMotionScope(child: MyApp()),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return ScreenUtilInit(
      designSize: const Size(360, 690),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        final lightTheme = AuroraTheme.build(
          themeProvider.visualTheme,
          Brightness.light,
          locale: context.locale,
          glass: themeProvider.glassTheme,
        );
        final darkTheme = AuroraTheme.build(
          themeProvider.visualTheme,
          Brightness.dark,
          locale: context.locale,
          glass: themeProvider.glassTheme,
        );

        return MaterialApp(
          navigatorKey: AuthSessionManager.navigatorKey,
          title: "The Egyptian International School In Al-Mi'rag",
          localizationsDelegates: context.localizationDelegates,
          supportedLocales: context.supportedLocales,
          locale: context.locale,
          debugShowCheckedModeBanner: false,
          builder: (context, child) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: isDark
                    ? const Color(0xFF0D1829)
                    : const Color(0xFFF4F8FC),
                statusBarIconBrightness:
                    isDark ? Brightness.light : Brightness.dark,
                statusBarBrightness:
                    isDark ? Brightness.dark : Brightness.light,
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          themeMode: themeProvider.themeMode,
          themeAnimationDuration: AuroraMotion.reduced(context)
              ? Duration.zero
              : AuroraMotion.timing(
                  themeProvider.visualTheme,
                  AuroraMotionRole.theme,
                ),
          themeAnimationCurve: AuroraMotion.curveFor(themeProvider.visualTheme),
          theme: lightTheme,
          darkTheme: darkTheme,
          initialRoute: SplashScreen.routeName,
          routes: {
            SplashScreen.routeName: (_) => const SplashScreen(),
            LoginScreen.routeName: (_) => const LoginScreen(),
            HomeScreen.routeName: (_) => const MainNavigationScreen(),
            MainNavigationScreen.routeName: (_) => const MainNavigationScreen(),
            NotificationCenterScreen.routeName: (_) =>
                const NotificationCenterScreen(),
            LandingScreen.routeName: (_) => const LandingScreen(),
            CreativityActivityService.routeName: (_) =>
                const CreativityActivityService(),
            MassagesScreen.routeName: (_) => const MassagesScreen(),
            ProfileScreen.routeName: (_) => const ProfileScreen(),
            BulletinScreen.routeName: (_) => const BulletinScreen(),
            WeeklyPlanScreen.routeName: (_) => const WeeklyPlanScreen(),
            StudentbookScreen.routeName: (_) => const StudentbookScreen(),
            ReportsScreen.routeName: (_) => const ReportsScreen(),
            MinistryreportsScreen.routeName: (_) =>
                const MinistryreportsScreen(),
            NewsletterScreen.routeName: (_) => const NewsletterScreen(),
            HomeworkScreen.routeName: (_) => const HomeworkScreen(),
            SettingScreen.routeName: (_) => const SettingScreen(),
            PrivacySecurityScreen.routeName: (_) =>
                const PrivacySecurityScreen(),
          },
        );
      },
    );
  }
}
