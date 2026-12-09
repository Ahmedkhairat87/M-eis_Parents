import 'widgets/aurora_login_layout.dart';
import '../widgets/aurora/aurora_components.dart';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:eism/core/managers/auth_session_manager.dart';
import 'package:eism/core/managers/strings_manager.dart';
import 'package:eism/ui/main_navigation_screen.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/push_notification_router.dart';
import 'package:eism/core/services/notification_service.dart';

import '../../core/data/api/api_client.dart';
import '../../core/data/repositories/auth_repository.dart';

class LoginScreen extends StatefulWidget {
  static const routeName = '/LoginScreen';
  const LoginScreen({super.key, this.repository});
  final AuthRepository? repository;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isLoading = false;

  late final AuthRepository _authRepository =
      widget.repository ?? AuthRepository(ApiClient());

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUsername = prefs.getString('saved_username');
    final savedPassword = prefs.getString('saved_password');

    if (mounted &&
        savedUsername != null &&
        savedPassword != null &&
        _usernameController.text.isEmpty &&
        _passwordController.text.isEmpty) {
      setState(() {
        _usernameController.text = savedUsername;
        _passwordController.text = savedPassword;
      });
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
        String deviceId = '';
        String deviceType = '';

        if (Platform.isAndroid) {
          final androidInfo = await deviceInfo.androidInfo;
          deviceId = androidInfo.id;
          deviceType = 'Android';
        } else if (Platform.isIOS) {
          final iosInfo = await deviceInfo.iosInfo;
          deviceId = iosInfo.identifierForVendor ?? '';
          deviceType = 'iOS';
        }

        String? currentFcmToken;
        try {
          // Await active FCM token synchronization to guarantee backend registration
          currentFcmToken = await NotificationService()
              .fetchTokenDirectly()
              .timeout(
                const Duration(seconds: 4),
                onTimeout: () {
                  debugPrint('[LoginScreen] FCM token sync timeout');
                  return null;
                },
              );
        } catch (e) {
          debugPrint('[LoginScreen] Error retrieving FCM token: $e');
        }

        currentFcmToken ??= await NotificationService().getSavedToken();

        final response = await _authRepository.login(
          username: _usernameController.text,
          password: _passwordController.text,
          deviceID: deviceId,
          deviceType: deviceType,
          fcmToken: currentFcmToken ?? '',
        );

        if (response.token != null) {
          AuthSessionManager.resetAuthFailureGuard();
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', response.token!);
          await prefs.setString('device_id', deviceId);
          await prefs.setString('device_type', deviceType);

          // Save credentials for easier login later if token expires
          await prefs.setString('saved_username', _usernameController.text);
          await prefs.setString('saved_password', _passwordController.text);

          if (mounted) {
            Navigator.pushReplacementNamed(
              context,
              MainNavigationScreen.routeName,
            );
          }
          PushNotificationRouter.instance.onLoginSuccess();
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(AppStrings.invalidCredentials.tr())),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => AuroraLoginLayout(
    form: Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.loginTitle.tr(),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppStrings.loginSubtitle.tr(),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('login-username'),
              controller: _usernameController,
              autofillHints: const [AutofillHints.username],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: AppStrings.username.tr(),
                prefixIcon: const Icon(Icons.person_outline),
                errorMaxLines: 4,
              ),
              validator: (value) => value == null || value.isEmpty
                  ? AppStrings.enterUsername.tr()
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('login-password'),
              controller: _passwordController,
              obscureText: !_isPasswordVisible,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleLogin(),
              decoration: InputDecoration(
                labelText: AppStrings.password.tr(),
                prefixIcon: const Icon(Icons.lock_outline),
                errorMaxLines: 4,
                suffixIcon: IconButton(
                  tooltip:
                      (_isPasswordVisible
                              ? 'aurora.hide_password'
                              : 'aurora.show_password')
                          .tr(),
                  icon: Icon(
                    _isPasswordVisible
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () =>
                      setState(() => _isPasswordVisible = !_isPasswordVisible),
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? AppStrings.enterPassword.tr()
                  : null,
            ),
            const SizedBox(height: 20),
            AuroraButton(
              key: const ValueKey('login-submit'),
              label: AppStrings.login.tr(),
              busyLabel: 'aurora.signing_in'.tr(),
              busy: _isLoading,
              onPressed: _handleLogin,
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.loginInfo.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ),
  );
}
