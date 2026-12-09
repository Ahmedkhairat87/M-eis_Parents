import 'dart:math' as math;
import '../../../core/theme/aurora_theme.dart';
import '../../widgets/aurora/aurora_layout.dart';
import '../../widgets/aurora/aurora_components.dart';
import '../../widgets/aurora/aurora_motion.dart';
import 'widgets/student_dashboard.dart';
import 'widgets/student_identity.dart';
import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'package:eism/core/data/repositories/notification_history_repository.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/core/providers/student_provider.dart';
import 'package:eism/ui/Student/bulletin_screen/bulletin_screen.dart';
import 'package:eism/ui/Student/homework_screen/homework_screen.dart';
import 'package:eism/ui/Student/ministryReports_screen/ministryReports_screen.dart';
import 'package:eism/ui/Student/reports_screen/reports_screen.dart';
import 'package:eism/ui/Student/studentBook_screen/studentBook_screen.dart';
import 'package:eism/ui/Student/weeklyPlan_screen/weeklyPlan_screen.dart';
import 'package:eism/ui/main_navigation_screen.dart';
import 'package:eism/ui/notification_center_screen/notification_center_screen.dart';
import 'package:eism/ui/widgets/app_drawer.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LandingScreen extends StatefulWidget {
  static const routeName = '/LandingScreen';
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with WidgetsBindingObserver {
  bool _hasUnreadNotifications = false;
  int _unreadCountGen = 0;
  StreamSubscription? _historySubscription;
  int? _lastStudentId;
  StudentProvider? _studentProvider;
  SharedPreferences? _prefs;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _historySubscription = NotificationHistoryRepository.onHistoryChanged
        .listen((_) {
          _checkUnreadCount();
        });
    _checkUnreadCount();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<StudentProvider>();
    if (_studentProvider != provider) {
      _studentProvider?.removeListener(_onStudentChanged);
      _studentProvider = provider;
      provider.addListener(_onStudentChanged);
    }
    final student = provider.selectedStudent;
    if (student?.id != _lastStudentId) {
      _lastStudentId = student?.id;
      _checkUnreadCount();
    }
  }

  void _onStudentChanged() {
    if (!mounted) return;
    setState(() => _hasUnreadNotifications = false);
    _checkUnreadCount();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _historySubscription?.cancel();
    _studentProvider?.removeListener(_onStudentChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkUnreadCount();
    }
  }

  Future<void> _checkUnreadCount() async {
    final currentGen = ++_unreadCountGen;
    try {
      if (!mounted) return;
      final studentProvider = Provider.of<StudentProvider>(
        context,
        listen: false,
      );
      final student = studentProvider.selectedStudent;

      final prefs = await SharedPreferences.getInstance();
      if (mounted) setState(() => _prefs = prefs);
      final accountKey = prefs.getString('saved_username');
      final token = prefs.getString('auth_token');

      // Boundary 1: Require authenticated session and selected student
      if (accountKey == null ||
          accountKey.isEmpty ||
          token == null ||
          token.isEmpty ||
          student == null) {
        if (mounted && currentGen == _unreadCountGen) {
          setState(() {
            _hasUnreadNotifications = false;
          });
        }
        return;
      }

      final studentId = student.id;

      // Authoritative Student Ownership Validation
      final isOwner =
          studentId != null &&
          studentProvider.isStudentOwnedByCurrentAccount(
            studentId,
            prefs: prefs,
          );
      if (!isOwner) {
        debugPrint(
          '[LandingScreen] Selected student $studentId not found in registered students. Clearing badge.',
        );
        if (mounted && currentGen == _unreadCountGen) {
          setState(() {
            _hasUnreadNotifications = false;
          });
        }
        return;
      }

      final count = await NotificationHistoryRepository().getUnreadCount(
        accountKey,
        studentId: studentId,
      );

      // Boundary 2: Revalidate session and student after async read
      final recheckedPrefs = await SharedPreferences.getInstance();
      final latestAccount = recheckedPrefs.getString('saved_username');
      final latestToken = recheckedPrefs.getString('auth_token');
      final latestStudent = studentProvider.selectedStudent;

      if (latestAccount != accountKey ||
          latestToken != token ||
          latestAccount == null ||
          latestToken == null ||
          latestToken.isEmpty ||
          latestStudent?.id != studentId ||
          !studentProvider.isStudentOwnedByCurrentAccount(
            studentId,
            prefs: recheckedPrefs,
          )) {
        debugPrint(
          '[LandingScreen] Session or student changed during unread count query. Aborting update.',
        );
        if (mounted && currentGen == _unreadCountGen) {
          setState(() {
            _hasUnreadNotifications = false;
          });
        }
        return;
      }

      if (mounted && currentGen == _unreadCountGen) {
        setState(() {
          _hasUnreadNotifications = count > 0;
        });
      }
    } catch (_) {
      if (mounted && currentGen == _unreadCountGen) {
        setState(() {
          _hasUnreadNotifications = false;
        });
      }
    }
  }

  void _returnToParent(BuildContext context) =>
      Navigator.pushNamedAndRemoveUntil(
        context,
        MainNavigationScreen.routeName,
        (route) => false,
      );
  static const _destinations = [
    StudentDestination(
      'weekly_plan',
      'student_portal.weekly_description',
      Icons.calendar_month_outlined,
      WeeklyPlanScreen.routeName,
    ),
    StudentDestination(
      'homework',
      'student_portal.homework_description',
      Icons.edit_note_outlined,
      HomeworkScreen.routeName,
    ),
    StudentDestination(
      'student_book',
      'student_portal.book_description',
      Icons.menu_book_outlined,
      StudentbookScreen.routeName,
    ),
    StudentDestination(
      'bulletin',
      'student_portal.bulletin_description',
      Icons.campaign_outlined,
      BulletinScreen.routeName,
    ),
    StudentDestination(
      'reports',
      'student_portal.reports_description',
      Icons.assessment_outlined,
      ReportsScreen.routeName,
    ),
    StudentDestination(
      'ministry_reports',
      'student_portal.ministry_description',
      Icons.account_balance_outlined,
      MinistryreportsScreen.routeName,
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final selected = provider.selectedStudent;
    final prefs = _prefs;
    bool valid() =>
        prefs != null &&
        selected?.id != null &&
        provider.isSelectionCurrent(prefs) &&
        provider.isStudentOwnedByCurrentAccount(selected!.id!, prefs: prefs) &&
        provider.selectedStudent?.id == selected.id;
    final student = valid()
        ? provider.registeredStudents.firstWhere((s) => s.id == selected!.id)
        : null;
    final identity = student == null
        ? null
        : StudentIdentity(provider.registeredStudentsAccountId!, student.id!);
    final media = MediaQuery.of(context);
    final panes = AuroraPanes.usable(media.size, media.displayFeatures);
    final minimumPaneWidth =
        280 * math.min(1.5, media.textScaler.scale(16) / 16);
    final separateIdentity =
        panes.length > 1 &&
        panes.first.width >= minimumPaneWidth &&
        panes[1].width >= minimumPaneWidth &&
        panes.first.height >= 240 &&
        panes[1].height >= 240;
    final inherited = Theme.of(context);
    return Theme(
      data: inherited.extension<AuroraDesign>() == null
          ? AuroraTheme.build(AuroraVisualTheme.signature, inherited.brightness)
          : inherited,
      child: Builder(
        builder: (context) {
          void open(String route) {
            if (valid()) {
              Navigator.pushNamed(context, route);
            } else {
              setState(() {});
            }
          }

          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop) _returnToParent(context);
            },
            child: AuroraDisplayFeaturePane(
              secondary: student != null && separateIdentity
                  ? Scaffold(
                      body: SafeArea(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: StudentContext(
                            student: student,
                            identity: identity!,
                            heroEnabled: true,
                          ),
                        ),
                      ),
                    )
                  : null,
              primary: Scaffold(
                appBar: AppBar(
                  title: Text('student_dashboard'.tr()),
                  actions: [
                    Stack(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.notifications_outlined),
                          tooltip: AppStrings.notifications.tr(),
                          onPressed: student == null
                              ? null
                              : () async {
                                  if (!valid()) return;
                                  await Navigator.pushNamed(
                                    context,
                                    NotificationCenterScreen.routeName,
                                    arguments: student.id,
                                  );
                                  if (mounted) _checkUnreadCount();
                                },
                        ),
                        if (_hasUnreadNotifications && student != null)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              key: const Key(
                                'student_notification_unread_badge',
                              ),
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
                    IconButton(
                      icon: const Icon(Icons.home_work_rounded),
                      tooltip: AppStrings.parentHome.tr(),
                      onPressed: () => _returnToParent(context),
                    ),
                  ],
                ),
                drawer: const AppDrawer(contextRole: DrawerContext.student),
                body: SafeArea(
                  child: student == null
                      ? SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: AuroraStateView(
                            kind: AuroraStateKind.empty,
                            title: 'student_portal.choose_student'.tr(),
                            message: 'student_portal.invalid_selection'.tr(),
                            actionLabel: AppStrings.parentHome.tr(),
                            onAction: () => _returnToParent(context),
                          ),
                        )
                      : AuroraIdentityContent(
                          identity: identity!,
                          child: StudentDashboard(
                            student: student,
                            identity: identity,
                            destinations: _destinations,
                            separateIdentity: separateIdentity,
                            onDestination: open,
                            scrollController: _scrollController,
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
