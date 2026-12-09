import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/providers/student_provider.dart';
import '../../../core/data/models/student_model.dart';
import '../../Student/landing_screen/widgets/student_identity.dart';
import '../../widgets/aurora/aurora_components.dart';
import '../../widgets/aurora/aurora_layout.dart';
import '../../widgets/aurora/aurora_motion.dart';
import 'profile_models.dart';

class ProfileTransitionRoute extends PageRouteBuilder<void> {
  static final _active = Expando<bool>('student-handoff');
  final AppProfile profile;
  ProfileTransitionRoute({
    required this.profile,
    StudentIdentity? identity,
    bool reducedMotion = false,
    Duration duration = const Duration(milliseconds: 220),
  }) : super(
         settings: const RouteSettings(name: '/StudentSelection'),
         pageBuilder: (context, animation, secondary) => MediaQuery(
           data: MediaQuery.of(context).copyWith(
             disableAnimations:
                 reducedMotion || MediaQuery.disableAnimationsOf(context),
           ),
           child: LoadingGateScreen(profile: profile, identity: identity),
         ),
         transitionDuration: reducedMotion ? Duration.zero : duration,
         reverseTransitionDuration: reducedMotion ? Duration.zero : duration,
         transitionsBuilder: (context, animation, secondary, child) =>
             AuroraMotion.reduced(context)
             ? child
             : FadeTransition(
                 opacity: animation.drive(
                   CurveTween(curve: AuroraMotion.easing(context)),
                 ),
                 child: child,
               ),
       );

  /// Acquire before pushing, so even multiple taps in one frame create one gate.
  static Future<void> open(BuildContext context, AppProfile profile) async {
    final navigator = Navigator.of(context);
    if (_active[navigator] == true) return;
    final provider = context.read<StudentProvider>();
    final account = provider.registeredStudentsAccountId;
    final id = profile.student?.id;
    if (account == null || id == null || id <= 0) return;
    _active[navigator] = true;
    try {
      await navigator.push(
        ProfileTransitionRoute(
          profile: profile,
          identity: StudentIdentity(account, id),
          reducedMotion: AuroraMotion.reduced(context),
          duration: AuroraMotion.duration(
            context,
            AuroraMotionRole.sharedElement,
          ),
        ),
      );
    } finally {
      _active[navigator] = false;
    }
  }
}

class LoadingGateScreen extends StatefulWidget {
  const LoadingGateScreen({super.key, required this.profile, this.identity});
  final AppProfile profile;
  final StudentIdentity? identity;
  @override
  State<LoadingGateScreen> createState() => _LoadingGateScreenState();
}

class _LoadingGateScreenState extends State<LoadingGateScreen> {
  bool _working = false, _failed = false;
  bool Function()? _valid;
  StudentModel? _student;
  StudentIdentity? _identity;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _select();
    });
  }

  Future<void> _select() async {
    if (_working) return;
    setState(() {
      _working = true;
      _failed = false;
      _student = null;
    });
    final provider = context.read<StudentProvider>();
    final route = ModalRoute.of(context)!;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || !route.isCurrent) return;
      final id = widget.profile.student?.id;
      final account = provider.registeredStudentsAccountId;
      final token = prefs.getString('auth_token');
      final username = prefs.getString('saved_username');
      bool valid() =>
          mounted &&
          route.isCurrent &&
          id != null &&
          account != null &&
          (widget.identity == null ||
              widget.identity == StudentIdentity(account, id)) &&
          prefs.getString('auth_token') == token &&
          prefs.getString('saved_username') == username &&
          provider.registeredStudentsAccountId == account &&
          provider.isStudentOwnedByCurrentAccount(id, prefs: prefs);
      _valid = valid;
      if (!valid()) throw StateError('Invalid student ownership');
      final student = provider.registeredStudents.firstWhere((s) => s.id == id);
      setState(() {
        _student = student;
        _identity = StudentIdentity(account!, id!);
      });
      final committed = await provider.setSelectedStudent(
        student,
        isValid: valid,
      );
      if (!mounted || !route.isCurrent) return;
      if (!committed ||
          !valid() ||
          !provider.isSelectionCurrent(prefs) ||
          provider.selectedStudent?.id != id) {
        throw StateError('Selection not committed');
      }
      // Navigation follows the committed business state, never animation time.
      final destination = context
          .findAncestorWidgetOfExactType<MaterialApp>()
          ?.routes?[widget.profile.targetRoute];
      final navigator = Navigator.of(context);
      if (destination == null) {
        navigator.pushNamedAndRemoveUntil(
          widget.profile.targetRoute,
          (_) => false,
        );
      } else {
        // Resolve the existing route's builder without changing its name or
        // arguments. The handoff's final leg also honors reduced motion.
        navigator.pushAndRemoveUntil(
          PageRouteBuilder<void>(
            settings: RouteSettings(name: widget.profile.targetRoute),
            transitionDuration: AuroraMotion.duration(
              context,
              AuroraMotionRole.sharedElement,
            ),
            reverseTransitionDuration: AuroraMotion.duration(
              context,
              AuroraMotionRole.sharedElement,
            ),
            pageBuilder: (context, animation, secondary) =>
                destination(context),
            transitionsBuilder: (context, animation, secondary, child) =>
                AuroraMotion.reduced(context)
                ? child
                : FadeTransition(
                    opacity: animation.drive(
                      CurveTween(curve: AuroraMotion.easing(context)),
                    ),
                    child: child,
                  ),
          ),
          (_) => false,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _student = null;
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<StudentProvider>();
    final valid = _valid?.call() ?? false;
    final student = valid ? _student : null;
    return AuroraDisplayFeaturePane(
      primary: Scaffold(
        appBar: AppBar(title: Text('student_portal.opening'.tr())),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: AuroraContentConstraints(
                maxWidth: 480,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (student != null && _identity != null) ...[
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: StudentIdentityMark(identity: _identity!),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        studentDisplayName(
                          student,
                          Localizations.localeOf(context),
                        ),
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 20),
                    ],
                    AuroraStateView(
                      kind: _failed
                          ? AuroraStateKind.error
                          : AuroraStateKind.loading,
                      title:
                          (_failed
                                  ? 'student_portal.selection_failed'
                                  : 'student_portal.opening')
                              .tr(),
                      message:
                          (_failed
                                  ? 'student_portal.selection_retry'
                                  : 'student_portal.committing')
                              .tr(),
                      actionLabel: _failed ? 'retry'.tr() : null,
                      onAction: _failed ? _select : null,
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () => Navigator.maybePop(context),
                      child: Text('cancel'.tr()),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
