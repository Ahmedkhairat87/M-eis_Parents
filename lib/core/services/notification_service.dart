import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:eism/core/data/models/notification_history_model.dart';
import 'package:eism/core/data/repositories/notification_history_repository.dart';
import 'package:eism/core/services/notification_payload_extractor.dart';
import 'package:eism/core/services/segue_parser.dart';
import 'push_notification_router.dart';

/// Top-level background message handler for FCM.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint("Handling a background message: ${message.messageId}");
  await NotificationService()._captureNotificationHistory(message);
}

typedef NotificationTapHandler = void Function(Map<String, dynamic> data);

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();
  static const Duration _apnsRegistrationTimeout =
  Duration(seconds: 30);

  static const Duration _apnsRetryInterval =
  Duration(seconds: 1);

  Future<String?>? _tokenGenerationFuture;
  FirebaseMessaging? messagingOverride;
  FlutterLocalNotificationsPlugin? localNotificationsPluginOverride;

  Stream<RemoteMessage>? onMessageStreamOverride;
  Stream<RemoteMessage>? onMessageOpenedAppStreamOverride;
  Stream<String>? onTokenRefreshStreamOverride;

  Future<RemoteMessage?> Function()? getInitialMessageOverride;
  Future<NotificationAppLaunchDetails?> Function()?
  getNotificationAppLaunchDetailsOverride;

  DidReceiveNotificationResponseCallback?
  onDidReceiveNotificationResponseCallback;

  FirebaseMessaging? get _messaging {
    if (messagingOverride != null) return messagingOverride;
    try {
      return FirebaseMessaging.instance;
    } catch (_) {
      return null;
    }
  }

  FlutterLocalNotificationsPlugin get _localNotificationsPlugin =>
      localNotificationsPluginOverride ?? FlutterLocalNotificationsPlugin();

  static const String _fcmTokenKey = 'fcm_token';
  static const int _maxPayloadSizeBytes = 10240; // 10KB defensive limit

  Future<void>? _initializationFuture;
  final List<StreamSubscription> _subscriptions = [];

  String? _lastHandledIdentity;
  String? _lastHandledPayloadString;
  DateTime? _lastHandledPayloadTime;

  /// Injection point for notification tap callbacks. Defaults to PushNotificationRouter.
  NotificationTapHandler? tapHandlerOverride;

  NotificationTapHandler get _tapHandler =>
      tapHandlerOverride ??
      PushNotificationRouter.instance.handleNotificationData;

  /// For unit testing only. Resets initialization guard and overrides.
  void resetForTesting() {
    _initializationFuture = null;
    _clearSubscriptionsSync();
    _lastHandledIdentity = null;
    _lastHandledPayloadString = null;
    _lastHandledPayloadTime = null;
    messagingOverride = null;
    localNotificationsPluginOverride = null;
    onMessageStreamOverride = null;
    onMessageOpenedAppStreamOverride = null;
    onTokenRefreshStreamOverride = null;
    getInitialMessageOverride = null;
    getNotificationAppLaunchDetailsOverride = null;
    onDidReceiveNotificationResponseCallback = null;
    tapHandlerOverride = null;
  }

  void _clearSubscriptionsSync() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
  }

  Future<void> _clearSubscriptions() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
  }

  /// Initializes Firebase and Notification settings concurrently-safely.
  Future<void> initialize() {
    if (_initializationFuture != null) {
      return _initializationFuture!;
    }
    _initializationFuture = _performInitialization().catchError((e, st) {
      _initializationFuture = null; // Allow retry on failure
      throw e;
    });
    return _initializationFuture!;
  }

  Future<void> _performInitialization() async {
    try {
// 1. Initialize Firebase.
      if (getInitialMessageOverride == null) {
        await Firebase.initializeApp();

        await FirebaseMessaging.instance.setAutoInitEnabled(true);

        FirebaseMessaging.onBackgroundMessage(
          _firebaseMessagingBackgroundHandler,
        );
      }

// 2. Initialize local notifications.
      await _setupLocalNotifications();

// 3. Configure foreground presentation.
      if (_messaging != null && getInitialMessageOverride == null) {
        await _messaging!.setForegroundNotificationPresentationOptions(
          alert: false,
          badge: true,
          sound: true,
        );

        await requestPermissions();
      }

// 4. Register notification listeners.
      debugPrint('[NotificationService] Setting up message listeners...');
      await _setupMessageListeners();
      debugPrint('[NotificationService] Message listeners ready.');

// 5. Start token generation without blocking app startup.
      if (_messaging != null && getInitialMessageOverride == null) {
        unawaited(getAndStoreToken());
      }
    } catch (e) {
      await _clearSubscriptions();
      rethrow;
    }
  }

  Future<void> _setupLocalNotifications() async {
    onDidReceiveNotificationResponseCallback = (NotificationResponse response) {
      _processStringPayload(response.payload);
    };

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsDarwin,
        );

    if (getNotificationAppLaunchDetailsOverride == null &&
        getInitialMessageOverride == null) {
      await _localNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse:
            onDidReceiveNotificationResponseCallback,
      );

      if (Platform.isAndroid) {
        const AndroidNotificationChannel channel = AndroidNotificationChannel(
          'high_importance_channel',
          'High Importance Notifications',
          description: 'This channel is used for important notifications.',
          importance: Importance.max,
        );

        await _localNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.createNotificationChannel(channel);
      }
    }
  }

  Future<void> requestPermissions() async {
    if (_messaging == null) return;

    try {
      final settings = await _messaging!.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      debugPrint(
        '[FCM] Permission status: ${settings.authorizationStatus}',
      );

      debugPrint('[FCM] Alert: ${settings.alert}');
      debugPrint('[FCM] Badge: ${settings.badge}');
      debugPrint('[FCM] Sound: ${settings.sound}');

      if (settings.authorizationStatus ==
          AuthorizationStatus.denied) {
        debugPrint('[FCM] Notification permission denied.');
      }
    } catch (e, stackTrace) {
      debugPrint('[FCM] Permission request error: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<String?> _waitForApnsToken() async {
    if (!Platform.isIOS) return null;

    final messaging = _messaging;
    if (messaging == null) return null;

    debugPrint('[FCM] Waiting for APNs registration...');

    final stopwatch = Stopwatch()..start();

    while (stopwatch.elapsed < _apnsRegistrationTimeout) {
      try {
        final apnsToken = await messaging.getAPNSToken();

        if (apnsToken != null && apnsToken.isNotEmpty) {
          debugPrint('[FCM] APNs token successfully received.');
          return apnsToken;
        }
      } catch (e) {
        debugPrint('[FCM] APNs token check error: $e');
      }

      await Future.delayed(_apnsRetryInterval);
    }

    debugPrint(
      '[FCM] ERROR: APNs token unavailable after '
          '${_apnsRegistrationTimeout.inSeconds} seconds.',
    );

    return null;
  }

  Map<String, dynamic> _normalizeMessageData(RemoteMessage message) {
    final data = Map<String, dynamic>.from(message.data);
    if (message.messageId != null && message.messageId!.isNotEmpty) {
      data['_fcm_msg_id'] = message.messageId;
    }
    if (message.notification != null) {
      if (message.notification!.title != null) {
        data['title'] = message.notification!.title;
      }
      if (message.notification!.body != null) {
        data['body'] = message.notification!.body;
      }
    }
    return data;
  }

  Future<void> _setupMessageListeners() async {
    await _clearSubscriptions();

    final messaging = _messaging;
    final isTestEnv =
        messagingOverride != null || getInitialMessageOverride != null;

    // 1. Foreground messages stream
    final onMessageStream =
        onMessageStreamOverride ??
        (isTestEnv
            ? const Stream<RemoteMessage>.empty()
            : FirebaseMessaging.onMessage);
    _subscriptions.add(
      onMessageStream.listen((RemoteMessage message) async {
        debugPrint('[NotificationService] Foreground message received');
        await _captureNotificationHistory(message);
        if (message.notification != null) {
          _showLocalNotification(message);
        }
      }),
    );

    // 2. Background message tap stream
    final onOpenedStream =
        onMessageOpenedAppStreamOverride ??
        (isTestEnv
            ? const Stream<RemoteMessage>.empty()
            : FirebaseMessaging.onMessageOpenedApp);
    _subscriptions.add(
      onOpenedStream.listen((RemoteMessage message) async {
        debugPrint('[NotificationService] App opened via notification tap');
        await _captureNotificationHistory(message);
        _processDataPayload(_normalizeMessageData(message));
      }),
    );

    // 3. Terminated app cold-start via FCM notification tap
    if (getInitialMessageOverride != null) {
      final initialFcmMessage = await getInitialMessageOverride!();
      if (initialFcmMessage != null) {
        debugPrint('[NotificationService] Cold start via FCM initial message');
        await _captureNotificationHistory(initialFcmMessage);
        _processDataPayload(_normalizeMessageData(initialFcmMessage));
      }
    } else if (messaging != null) {
      try {
        final initialFcmMessage = await messaging
            .getInitialMessage()
            .timeout(const Duration(seconds: 2), onTimeout: () => null);
        if (initialFcmMessage != null) {
          debugPrint(
            '[NotificationService] Cold start via FCM initial message',
          );
          await _captureNotificationHistory(initialFcmMessage);
          _processDataPayload(_normalizeMessageData(initialFcmMessage));
        }
      } catch (_) {}
    }

    // 4. Terminated app cold-start via Local notification tap
    if (getNotificationAppLaunchDetailsOverride != null) {
      final localLaunchDetails =
          await getNotificationAppLaunchDetailsOverride!();
      if (localLaunchDetails != null &&
          localLaunchDetails.didNotificationLaunchApp &&
          localLaunchDetails.notificationResponse != null) {
        debugPrint(
          '[NotificationService] Cold start via Local notification tap',
        );
        _processStringPayload(localLaunchDetails.notificationResponse!.payload);
      }
    } else if (!isTestEnv) {
      try {
        final localLaunchDetails = await _localNotificationsPlugin
            .getNotificationAppLaunchDetails()
            .timeout(const Duration(seconds: 3), onTimeout: () => null);
        if (localLaunchDetails != null &&
            localLaunchDetails.didNotificationLaunchApp &&
            localLaunchDetails.notificationResponse != null) {
          debugPrint(
            '[NotificationService] Cold start via Local notification tap',
          );
          _processStringPayload(
            localLaunchDetails.notificationResponse!.payload,
          );
        }
      } catch (_) {}
    }

    // 5. Token refresh listener
    final tokenRefreshStream =
        onTokenRefreshStreamOverride ??
        (isTestEnv
            ? const Stream<String>.empty()
            : (messaging != null
                  ? messaging.onTokenRefresh
                  : const Stream<String>.empty()));
    _subscriptions.add(
      tokenRefreshStream.listen((newToken) async {
        debugPrint('[NotificationService] FCM Token refreshed');
        await _saveToken(newToken);
      }),
    );
  }

  String _safeJsonEncode(Map<String, dynamic> data) {
    try {
      return jsonEncode(data);
    } catch (_) {
      final safeMap = data.map(
        (key, value) => MapEntry(key.toString(), value?.toString()),
      );
      return jsonEncode(safeMap);
    }
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    RemoteNotification? notification = message.notification;

    if (notification != null && !kIsWeb) {
      final payloadMap = _normalizeMessageData(message);
      final jsonPayload = _safeJsonEncode(payloadMap);

      try {
        await _localNotificationsPlugin.show(
          notification.hashCode,
          notification.title,
          notification.body,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'high_importance_channel',
              'High Importance Notifications',
              channelDescription:
                  'This channel is used for important notifications.',
              importance: Importance.max,
              priority: Priority.high,
              icon: '@mipmap/ic_launcher',
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
            ),
          ),
          payload: jsonPayload,
        );
      } catch (e) {
        debugPrint('[NotificationService] Local notification show failed');
      }
    }
  }

  /// Expose helper for testing real stream listener & local notification registration
  Future<void> setupMessageListenersForTesting() async {
    await _setupLocalNotifications();
    await _setupMessageListeners();
  }

  /// Expose helper for testing JSON decoding & payload transport
  void processStringPayloadForTesting(String? payload) {
    _processStringPayload(payload);
  }

  /// Expose helper for testing data payload transport
  void processDataPayloadForTesting(Map<String, dynamic> data) {
    _processDataPayload(data);
  }

  void _processStringPayload(String? payload) {
    if (payload == null || payload.trim().isEmpty) return;

    // UTF-8 Byte length check
    if (utf8.encode(payload).length > _maxPayloadSizeBytes) {
      debugPrint(
        '[NotificationService] Rejected oversized notification payload string',
      );
      return;
    }

    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        _processDataPayload(decoded);
      }
    } catch (e) {
      debugPrint('[NotificationService] Invalid JSON payload');
    }
  }

  String? _getNotificationIdentity(Map<String, dynamic> data) {
    if (data.containsKey('_fcm_msg_id') && data['_fcm_msg_id'] != null) {
      return data['_fcm_msg_id'].toString();
    }
    if (data.containsKey('messageId') && data['messageId'] != null) {
      return data['messageId'].toString();
    }
    if (data.containsKey('id') && data['id'] != null) {
      return data['id'].toString();
    }
    return null;
  }

  Future<bool> _captureHistoryFromData(
    String accountKeyAtStart,
    String tokenAtStart,
    Map<String, dynamic> data, {
    String? fcmMessageId,
    DateTime? sentTime,
    bool isRead = false,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final currentAccountKey = prefs.getString('saved_username');
      final currentToken = prefs.getString('auth_token');

      // Account/Session boundary check
      if (currentAccountKey != accountKeyAtStart ||
          currentToken != tokenAtStart ||
          currentAccountKey == null ||
          currentAccountKey.isEmpty ||
          currentToken == null ||
          currentToken.isEmpty) {
        debugPrint(
          '[NotificationService] Account or token invalid during history capture. Aborting persistence.',
        );
        return false;
      }

      final title = data['title'] ?? data['Title'] ?? '';
      final body = data['body'] ?? data['Body'] ?? '';
      final subtitle = data['subtitle'] ?? data['SubTitle'] ?? '';

      // Ignore silent tracking updates without content
      if (title.toString().trim().isEmpty &&
          body.toString().trim().isEmpty &&
          data.isEmpty) {
        return false;
      }

      String argsStr = '';
      String? parsedAction;
      int? studentId;

      final extractResult = NotificationPayloadExtractor.extract(data);
      if (extractResult.isSuccess && extractResult.segueString != null) {
        argsStr = extractResult.segueString!;
        final parseResult = SegueParser.parse(argsStr);
        if (parseResult.isSuccess && parseResult.parsedSegue != null) {
          final segue = parseResult.parsedSegue!;
          parsedAction = segue.action.name;
          if (segue.isStudentAction && segue.studentId > 0) {
            studentId = segue.studentId;
          } else {
            studentId = null;
          }
        }
      }

      final identity = fcmMessageId ?? _getNotificationIdentity(data);

      final model = NotificationHistoryModel(
        id: identity ?? DateTime.now().millisecondsSinceEpoch.toString(),
        title: title.toString(),
        body: body.toString(),
        subtitle: subtitle.toString(),
        argsString: argsStr,
        parsedAction: parsedAction,
        studentId: studentId,
        receivedAt: sentTime ?? DateTime.now(),
        isRead: isRead,
        fcmMessageId: identity,
      );

      final repo = NotificationHistoryRepository();
      return await repo.saveNotification(
        currentAccountKey,
        model,
        expectedToken: currentToken,
      );
    } catch (e) {
      debugPrint(
        '[NotificationService] Failed to capture notification history: $e',
      );
      return false;
    }
  }

  Future<bool> _captureNotificationHistory(RemoteMessage message) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final accountKey = prefs.getString('saved_username');
      final token = prefs.getString('auth_token');
      if (accountKey == null ||
          accountKey.isEmpty ||
          token == null ||
          token.isEmpty) {
        return false; // Cannot bind notification without an active authenticated session
      }

      final data = _normalizeMessageData(message);

      return await _captureHistoryFromData(
        accountKey,
        token,
        data,
        fcmMessageId: message.messageId,
        sentTime: message.sentTime,
        isRead: false,
      );
    } catch (e) {
      debugPrint(
        '[NotificationService] Failed to capture notification history: $e',
      );
      return false;
    }
  }

  String _getCanonicalPayloadString(Map<String, dynamic> data) {
    final sortedMap = SplayTreeMap<String, dynamic>.from(data);
    return jsonEncode(sortedMap);
  }

  void _processDataPayload(Map<String, dynamic> data) {
    if (data.isEmpty) return;

    final jsonStr = _safeJsonEncode(data);
    if (utf8.encode(jsonStr).length > _maxPayloadSizeBytes) {
      debugPrint('[NotificationService] Rejected oversized data map');
      return;
    }

    final identity = _getNotificationIdentity(data);
    final canonicalString = _getCanonicalPayloadString(data);

    // 1. Always attempt read-state persistence on every tap (independent of navigation deduplication)
    if (identity != null) {
      unawaited(_markNotificationAsRead(identity, data));
    }

    // 2. Navigation tap deduplication (suppresses duplicate route pushes within 1 second)
    if (_lastHandledPayloadTime != null) {
      if (identity != null && _lastHandledIdentity == identity) {
        if (DateTime.now().difference(_lastHandledPayloadTime!) <
            const Duration(seconds: 1)) {
          return; // Suppress duplicate navigation ONLY
        }
      } else if (identity == null &&
          _lastHandledPayloadString == canonicalString) {
        if (DateTime.now().difference(_lastHandledPayloadTime!) <
            const Duration(seconds: 1)) {
          return; // Suppress duplicate navigation
        }
      }
    }

    _lastHandledIdentity = identity;
    _lastHandledPayloadString = canonicalString;
    _lastHandledPayloadTime = DateTime.now();

    // 3. Dispatch navigation synchronously
    _tapHandler(data);
  }

  Future<bool> _markNotificationAsRead(
    String id,
    Map<String, dynamic> data,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final accountKey = prefs.getString('saved_username');
      final token = prefs.getString('auth_token');
      if (accountKey != null &&
          accountKey.isNotEmpty &&
          token != null &&
          token.isNotEmpty) {
        final repo = NotificationHistoryRepository();
        final status = await repo.markAsRead(
          accountKey,
          id,
          expectedToken: token,
        );

        if (status == MarkReadResult.notFound) {
          // Record was not in history yet (e.g. cold-start local notification tap).
          // Attempt to capture history now as read.
          return await _captureHistoryFromData(
            accountKey,
            token,
            data,
            fcmMessageId: id,
            isRead: true,
          );
        } else if (status == MarkReadResult.storageFailure) {
          debugPrint(
            '[NotificationService] Storage failure during markAsRead. Will NOT create duplicate fallback record.',
          );
          return false;
        }

        return true;
      }
    } catch (e) {
      debugPrint('[NotificationService] Failed to mark read: $e');
    }
    return false;
  }

  Future<void> getAndStoreToken() async {
    if (_messaging == null) return;

    if (_tokenGenerationFuture != null) {
      await _tokenGenerationFuture;
      return;
    }

    final future = _generateAndStoreToken();

    _tokenGenerationFuture = future;

    try {
      await future;
    } finally {
      _tokenGenerationFuture = null;
    }
  }

  Future<String?> _generateAndStoreToken() async {
    final messaging = _messaging;

    if (messaging == null) return null;

    try {
      if (Platform.isIOS) {
        final apnsToken = await _waitForApnsToken();

        if (apnsToken == null) {
          debugPrint(
            '[FCM] Token generation cancelled: APNs unavailable.',
          );
          return null;
        }
      }

      final token = await messaging.getToken();

      if (token == null || token.isEmpty) {
        debugPrint('[FCM] Firebase returned an empty token.');
        return null;
      }

      debugPrint('[FCM] FCM token generated successfully.');
      if (kDebugMode) {
        debugPrint('[FCM] FCM Token (debug): $token');
      }

      await _saveToken(token);

      return token;
    } catch (e, stackTrace) {
      debugPrint('[FCM] Token generation failed: $e');
      debugPrintStack(stackTrace: stackTrace);

      return null;
    }
  }

  /// Expose helper for LoginScreen to wait for and retrieve fresh token
  Future<String?> fetchTokenDirectly() async {
    await getAndStoreToken();

    return getSavedToken();
  }

  Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_fcmTokenKey, token);
  }

  Future<String?> getSavedToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_fcmTokenKey);
  }
}
