import 'package:eism/core/data/api/api_client.dart';
import 'package:eism/core/data/models/notification/NotificationResponse.dart';
import 'package:eism/core/data/repositories/notification_center_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationCenterService {
  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  static Future<NotificationResponse?> getNotifications() async {
    final repo = NotificationCenterRepository(ApiClient());
    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) return null;
      return await repo.getNotifications(token: token);
    } catch (e, st) {
      debugPrint('[NotificationCenterService] getNotifications error: $e');
      debugPrint('$st');
      return null;
    } finally {
      repo.dispose();
    }
  }

  static Future<bool> readOne({required num serNo}) async {
    final repo = NotificationCenterRepository(ApiClient());
    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) return false;
      return await repo.readOne(token: token, serNo: serNo);
    } catch (e) {
      debugPrint('[NotificationCenterService] readOne error: $e');
      return false;
    } finally {
      repo.dispose();
    }
  }

  static Future<bool> readAll() async {
    final repo = NotificationCenterRepository(ApiClient());
    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) return false;
      return await repo.readAll(token: token);
    } catch (e) {
      debugPrint('[NotificationCenterService] readAll error: $e');
      return false;
    } finally {
      repo.dispose();
    }
  }
}
