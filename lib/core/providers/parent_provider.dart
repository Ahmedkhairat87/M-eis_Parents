import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/models/login_response.dart';

class ParentProvider extends ChangeNotifier {
  static const String _parentKey = 'parent_data';

  FamilyData? _parentData;
  int _version = 0;

  FamilyData? get parentData => _parentData;

  ParentProvider() {
    _loadParentData();
  }

  Future<void> _loadParentData() async {
    final prefs = await SharedPreferences.getInstance();
    final savedParentJson = prefs.getString(_parentKey);
    if (savedParentJson != null) {
      try {
        _parentData = FamilyData.fromJson(jsonDecode(savedParentJson));
        notifyListeners();
      } catch (e) {
        debugPrint('Error loading parent data: $e');
      }
    }
  }

  Future<void> setParentData(
    FamilyData data, {
    String? expectedToken,
    String? expectedAccountKey,
  }) async {
    final version = ++_version;
    final prefs = await SharedPreferences.getInstance();
    bool valid() =>
        version == _version &&
        (expectedToken == null ||
            prefs.getString('auth_token') == expectedToken) &&
        (expectedAccountKey == null ||
            prefs.getString('saved_username') == expectedAccountKey);
    if (!valid()) return;
    final payload = jsonEncode(data.toJson());
    final saved = await prefs.setString(_parentKey, payload);
    if (!valid()) {
      if (version == _version && prefs.getString(_parentKey) == payload) {
        await prefs.remove(_parentKey);
      }
      return;
    }
    if (saved) {
      _parentData = data;
      notifyListeners();
    }
  }

  void clearParentData() async {
    final version = ++_version;
    _parentData = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (version == _version) await prefs.remove(_parentKey);
  }
}
