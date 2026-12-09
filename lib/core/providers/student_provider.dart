import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/student_model.dart';
import '../services/push_notification_router.dart';

class StudentProvider extends ChangeNotifier {
  static const String _studentKey = 'selected_student_data';

  StudentModel? _selectedStudent;
  List<StudentModel> _registeredStudents = [];
  String? _registeredStudentsAccountId;
  int _selectionVersion = 0;
  int _registrationVersion = 0;
  bool _disposed = false;
  String? _registeredStudentsToken;
  String? _registeredStudentsUsername;
  String? _selectedAccountId, _selectedToken, _selectedUsername;

  /// Whether the committed selection belongs to this exact current session.
  /// Ownership remains a separate check against the latest registered list.
  bool isSelectionCurrent(SharedPreferences prefs) =>
      !_disposed &&
      _selectedStudent != null &&
      _selectedAccountId != null &&
      _selectedAccountId == _getStableAccountIdentifier(prefs) &&
      _selectedToken == prefs.getString('auth_token') &&
      _selectedUsername == prefs.getString('saved_username');

  // Serialized execution queue for SharedPreferences operations
  Future<void> _persistenceQueue = Future.value();

  StudentModel? get selectedStudent => _selectedStudent;
  List<StudentModel> get registeredStudents =>
      List.unmodifiable(_registeredStudents);
  String? get registeredStudentsAccountId => _registeredStudentsAccountId;

  StudentProvider() {
    PushNotificationRouter.instance.registerStudentProvider(this);
    _loadSelectedStudent();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_selectionVersion;
    ++_registrationVersion;
    PushNotificationRouter.instance.unregisterStudentProvider(this);
    super.dispose();
  }

  Future<T> _enqueuePersistence<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _persistenceQueue = _persistenceQueue.then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  String? _getStableAccountIdentifier(SharedPreferences prefs) {
    final token = prefs.getString('auth_token');
    if (token == null || token.isEmpty) return null;

    final savedParentJson = prefs.getString('parent_data');
    if (savedParentJson != null && savedParentJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(savedParentJson);
        if (decoded is Map<String, dynamic>) {
          final fatherId = decoded['father_id'];
          if (fatherId != null && fatherId.toString().isNotEmpty) {
            return 'father_${fatherId.toString()}';
          }
          final barCode = decoded['bar_code'];
          if (barCode != null && barCode.toString().isNotEmpty) {
            return 'barcode_${barCode.toString()}';
          }
        }
      } catch (_) {}
    }

    final savedUsername = prefs.getString('saved_username');
    if (savedUsername != null && savedUsername.isNotEmpty) {
      return 'user_$savedUsername';
    }

    return null;
  }

  /// Binds registered students to the authenticated account session.
  /// If expectedToken or expectedAccountKey is supplied and mismatch current session,
  /// or if session is unauthenticated, the update is rejected.
  Future<bool> setRegisteredStudents(
    List<StudentModel> students, {
    String? expectedToken,
    String? expectedAccountKey,
  }) async {
    final version = ++_registrationVersion;
    final prefs = await SharedPreferences.getInstance();
    if (_disposed || version != _registrationVersion) return false;
    final token = prefs.getString('auth_token');
    final username = prefs.getString('saved_username');
    if ((expectedToken != null && expectedToken != token) ||
        (expectedAccountKey != null && expectedAccountKey != username)) {
      return false;
    }
    final accountId = _getStableAccountIdentifier(prefs);
    if (accountId == null) {
      _registeredStudents = [];
      _registeredStudentsAccountId = null;
      _registeredStudentsToken = null;
      _registeredStudentsUsername = null;
      notifyListeners();
      return false;
    }
    _registeredStudents = List.from(students);
    _registeredStudentsAccountId = accountId;
    _registeredStudentsToken = token;
    _registeredStudentsUsername = username;
    notifyListeners();
    return true;
  }

  /// Ownership is valid only in the authenticated session that supplied the list.
  bool isStudentOwnedByCurrentAccount(
    int studentId, {
    required SharedPreferences prefs,
  }) {
    return !_disposed &&
        studentId > 0 &&
        _registeredStudentsAccountId != null &&
        _registeredStudentsAccountId == _getStableAccountIdentifier(prefs) &&
        _registeredStudentsToken == prefs.getString('auth_token') &&
        _registeredStudentsUsername == prefs.getString('saved_username') &&
        _registeredStudents.any((student) => student.id == studentId);
  }

  Future<void> _loadSelectedStudent() async {
    final currentVersion = _selectionVersion;

    await _enqueuePersistence(() async {
      if (currentVersion != _selectionVersion) return;

      final prefs = await SharedPreferences.getInstance();
      if (currentVersion != _selectionVersion) return;

      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        if (currentVersion == _selectionVersion) {
          _selectedStudent = null;
        }
        return;
      }

      final accountId = _getStableAccountIdentifier(prefs);
      final savedStudentJson = prefs.getString(_studentKey);

      if (savedStudentJson != null) {
        try {
          final decoded = jsonDecode(savedStudentJson);
          if (decoded is Map<String, dynamic> &&
              decoded.containsKey('student')) {
            final savedAccountId = decoded['account_id'] as String?;
            if (accountId == null || savedAccountId != accountId) {
              if (currentVersion == _selectionVersion) {
                _selectedStudent = null;
                final checkSaved = prefs.getString(_studentKey);
                if (checkSaved == savedStudentJson &&
                    currentVersion == _selectionVersion) {
                  await prefs.remove(_studentKey);
                }
              }
              return;
            }

            final studentJson = decoded['student'];
            if (currentVersion == _selectionVersion) {
              _selectedStudent = StudentModel.fromJson(
                Map<String, dynamic>.from(studentJson),
              );
              _selectedAccountId = accountId;
              _selectedToken = token;
              _selectedUsername = prefs.getString('saved_username');
              notifyListeners();
            }
          } else {
            if (currentVersion == _selectionVersion) {
              _selectedStudent = null;
              final checkSaved = prefs.getString(_studentKey);
              if (checkSaved == savedStudentJson &&
                  currentVersion == _selectionVersion) {
                await prefs.remove(_studentKey);
              }
            }
            return;
          }
        } catch (e) {
          debugPrint('Error loading student: $e');
        }
      }
    });
  }

  /// Sets the selected student and persists it to SharedPreferences.
  /// Re-validates session token and stable account identity before disk write and memory mutation.
  Future<bool> setSelectedStudent(
    StudentModel student, {
    bool Function()? isValid,
  }) async {
    final currentVersion = ++_selectionVersion;
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    final username = prefs.getString('saved_username');
    final accountId = _getStableAccountIdentifier(prefs);

    bool valid() =>
        !_disposed &&
        currentVersion == _selectionVersion &&
        token != null &&
        token.isNotEmpty &&
        accountId != null &&
        prefs.getString('auth_token') == token &&
        prefs.getString('saved_username') == username &&
        _getStableAccountIdentifier(prefs) == accountId &&
        (isValid == null || isValid());

    return _enqueuePersistence<bool>(() async {
      if (!valid()) return false;
      final payload = jsonEncode({
        'account_id': accountId,
        'student': student.toJson(),
      });
      final saved = await prefs.setString(_studentKey, payload);
      if (!saved || !valid()) {
        // Remove only this operation's value; never erase a replacement.
        if (currentVersion == _selectionVersion &&
            prefs.getString(_studentKey) == payload) {
          await prefs.remove(_studentKey);
        }
        return false;
      }
      _selectedStudent = student;
      _selectedAccountId = accountId;
      _selectedToken = token;
      _selectedUsername = username;
      notifyListeners();
      return true;
    });
  }

  Future<void> clearSelectedStudent() async {
    _selectedAccountId = _selectedToken = _selectedUsername = null;
    ++_registrationVersion;
    _registeredStudentsToken = null;
    _registeredStudentsUsername = null;
    final currentVersion = ++_selectionVersion;
    _selectedStudent = null;
    _registeredStudents = [];
    _registeredStudentsAccountId = null;
    notifyListeners();

    await _enqueuePersistence(() async {
      if (currentVersion == _selectionVersion) {
        final prefs = await SharedPreferences.getInstance();
        if (currentVersion == _selectionVersion) {
          await prefs.remove(_studentKey);
        }
      }
    });
  }
}
