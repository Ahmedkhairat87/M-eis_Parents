import 'widgets/aurora_dashboard.dart';
import '../widgets/aurora/aurora_motion.dart';
import '../../core/theme/aurora_theme.dart';
import '../massages_screen/massages_screen.dart';
import '../Student/newsletter_screen/newsletter_screen.dart';
import '../profile_screen/profile_screen.dart';
import 'dart:async';
import 'package:eism/core/app_style.dart';
import 'package:eism/core/data/repositories/notification_history_repository.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/core/providers/student_provider.dart';
import 'package:eism/ui/notification_center_screen/notification_center_screen.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';

import 'package:eism/ui/widgets/app_drawer.dart';

// Added from ProfileSelectionScreen
import 'package:eism/ui/login_screen/widgets/profile_models.dart';
import 'package:eism/ui/login_screen/widgets/profile_transition.dart';
import 'package:eism/ui/Student/landing_screen/landing_screen.dart';
import '../../core/data/api/api_client.dart';
import '../../core/data/models/student_model.dart';
import '../../core/data/models/login_response.dart';
import '../../core/data/repositories/notification_center_repository.dart';
import '../../core/data/repositories/student_repository.dart';
import '../../core/data/repositories/parent_repository.dart';
import '../../core/providers/parent_provider.dart';

class HomeScreen extends StatefulWidget {
  static const routeName = '/HomeScreenContent';
  const HomeScreen({
    super.key,
    this.onSelectTab,
    this.studentRepository,
    this.parentRepository,
  });
  final ValueChanged<int>? onSelectTab;
  final StudentRepository? studentRepository;
  final ParentRepository? parentRepository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final StudentRepository _studentRepository =
      widget.studentRepository ?? StudentRepository(ApiClient());
  late final ParentRepository _parentRepository =
      widget.parentRepository ?? ParentRepository(ApiClient());
  List<AppProfile> _profiles = [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _hasUnreadNotifications = false;
  int _unreadCountGeneration = 0;
  StreamSubscription? _historySubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _historySubscription = NotificationHistoryRepository.onHistoryChanged
        .listen((_) {
          _checkUnreadCount();
        });

    _fetchInitialData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _historySubscription?.cancel();
    if (widget.studentRepository == null) _studentRepository.dispose();
    if (widget.parentRepository == null) _parentRepository.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkUnreadCount();
    }
  }

  Future<void> _checkUnreadCount() async {
    final currentGen = ++_unreadCountGeneration;
    try {
      final prefs = await SharedPreferences.getInstance();
      final accountKey = prefs.getString('saved_username');
      final token = prefs.getString('auth_token');

      if (accountKey == null ||
          accountKey.isEmpty ||
          token == null ||
          token.isEmpty) {
        if (mounted && currentGen == _unreadCountGeneration) {
          setState(() {
            _hasUnreadNotifications = false;
          });
        }
        return;
      }

      var unread =
          await NotificationHistoryRepository().getUnreadCount(accountKey) > 0;

      if (!unread && widget.studentRepository == null) {
        final apiRepo = NotificationCenterRepository(ApiClient());
        try {
          final apiResponse = await apiRepo.getNotifications(token: token);
          final items = apiResponse?.data ?? [];
          unread = items.any((item) => item.status != 1);
        } catch (_) {
          // Keep local unread state if API is unreachable
        } finally {
          apiRepo.dispose();
        }
      }

      final recheckedPrefs = await SharedPreferences.getInstance();
      final latestAccount = recheckedPrefs.getString('saved_username');
      final latestToken = recheckedPrefs.getString('auth_token');

      if (latestAccount != accountKey ||
          latestToken != token ||
          latestAccount == null ||
          latestToken == null ||
          latestToken.isEmpty) {
        if (mounted && currentGen == _unreadCountGeneration) {
          setState(() {
            _hasUnreadNotifications = false;
          });
        }
        return;
      }

      if (mounted && currentGen == _unreadCountGeneration) {
        setState(() {
          _hasUnreadNotifications = unread;
        });
      }
    } catch (_) {
      if (mounted && currentGen == _unreadCountGeneration) {
        setState(() {
          _hasUnreadNotifications = false;
        });
      }
    }
  }

  Future<void> _fetchInitialData() async {
    _checkUnreadCount();
    try {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';
      final accountKey = prefs.getString('saved_username');
      bool sessionValid() =>
          mounted &&
          token.isNotEmpty &&
          prefs.getString('auth_token') == token &&
          prefs.getString('saved_username') == accountKey;
      final deviceID = prefs.getString('device_id') ?? '';
      final deviceType = prefs.getString('device_type') ?? '';

      // Fetch parent data and students in parallel
      final results = await Future.wait([
        _parentRepository.getParentProfile(token),
        _studentRepository.getRegisteredStudents(
          token: token,
          deviceID: deviceID,
          deviceType: deviceType,
        ),
      ]);

      final FamilyData? parentData = results[0] as FamilyData?;
      final List<StudentModel> students = results[1] as List<StudentModel>;

      if (!sessionValid()) return;
      if (mounted) {
        if (parentData != null) {
          await Provider.of<ParentProvider>(
            context,
            listen: false,
          ).setParentData(
            parentData,
            expectedToken: token,
            expectedAccountKey: accountKey,
          );
        }
        if (!sessionValid() || !mounted) return;
        final accepted =
            await Provider.of<StudentProvider>(
              context,
              listen: false,
            ).setRegisteredStudents(
              students,
              expectedToken: token,
              expectedAccountKey: accountKey,
            );
        if (!accepted || !sessionValid()) return;
      }

      // Map API data to UI Profiles (Students only - no parent button as Home IS the parent portal)
      final List<AppProfile> loadedProfiles = [];

      for (var student in students) {
        loadedProfiles.add(
          AppProfile(
            name: student.name ?? 'Student',
            color: AppStyle.primaryBlue,
            targetRoute: LandingScreen.routeName,
            student: student,
          ),
        );
      }

      if (mounted) {
        setState(() {
          _profiles = loadedProfiles;
          _isLoading = false;
          _hasError = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching initial data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
        final isTestEnv = WidgetsBinding.instance.runtimeType
            .toString()
            .contains('Test');
        if (!isTestEnv) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppStrings.loadError.tr()),
              action: SnackBarAction(
                label: AppStrings.retry.tr(),
                onPressed: _fetchInitialData,
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Compatibility for existing callers that supply a plain Material theme.
    final inherited = Theme.of(context);
    return Theme(
      data: inherited.extension<AuroraDesign>() == null
          ? AuroraTheme.build(AuroraVisualTheme.signature, inherited.brightness)
          : inherited,
      child: Builder(
        builder: (context) {
          final parent = context.watch<ParentProvider>().parentData;
          final ar = Localizations.localeOf(context).languageCode == 'ar';
          return Scaffold(
            appBar: AppBar(
              title: Text(AppStrings.home.tr()),
              actions: [
                Stack(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.notifications_outlined),
                      tooltip: AppStrings.notifications.tr(),
                      onPressed: () async {
                        await Navigator.pushNamed(
                          context,
                          NotificationCenterScreen.routeName,
                        );
                        if (mounted) _checkUnreadCount();
                      },
                    ),
                    if (_hasUnreadNotifications)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          key: const Key('home_notification_unread_badge'),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            drawer: const AppDrawer(contextRole: DrawerContext.parent),
            body: AuroraEntrance(
              child: AuroraDashboard(
                profiles: _profiles,
                loading: _isLoading,
                error: _hasError,
                parentName:
                    (ar ? parent?.fatherFullnameA : parent?.fatherFullname) ??
                    '',
                selectedStudentId: context
                    .watch<StudentProvider>()
                    .selectedStudent
                    ?.id,
                onRetry: _fetchInitialData,
                onProfile: (profile) =>
                    ProfileTransitionRoute.open(context, profile),
                onDestination: (index) {
                  if (widget.onSelectTab != null) {
                    widget.onSelectTab!(index);
                    return;
                  }
                  Navigator.pushNamed(context, switch (index) {
                    1 => MassagesScreen.routeName,
                    2 => NewsletterScreen.routeName,
                    _ => ProfileScreen.routeName,
                  });
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
