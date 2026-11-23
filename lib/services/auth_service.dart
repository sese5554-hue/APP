import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService extends ChangeNotifier {
  AuthService._()
      : _dio = Dio(BaseOptions(
          baseUrl: const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://10.0.2.2:3000',
          ),
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ));

  static final AuthService instance = AuthService._();
  final Dio _dio;
  String? _token;
  Map<String, dynamic>? _user;

  String? get token => _token;
  Map<String, dynamic>? get user => _user;
  bool get isSignedIn => _token != null && _user != null;

  Future<void> restoreSession() async {
    final preferences = await SharedPreferences.getInstance();
    _token = preferences.getString('clean_plate_token');
    final encodedUser = preferences.getString('clean_plate_user');
    if (_token == null || encodedUser == null) {
      await _clearSession(preferences);
      return;
    }
    try {
      final response = await _dio.get(
        '/api/auth/me',
        options: Options(headers: {'Authorization': 'Bearer $_token'}),
      );
      _user = Map<String, dynamic>.from(response.data['user'] as Map);
      await preferences.setString('clean_plate_user', jsonEncode(_user));
    } catch (_) {
      await _clearSession(preferences);
    }
  }

  Future<void> login({required String email, required String password}) async {
    await _authenticate('/api/auth/login', {
      'email': email.trim(),
      'password': password,
    });
  }

  Future<void> signUp({
    required String email,
    required String nickname,
    required String password,
  }) async {
    await _authenticate('/api/auth/signup', {
      'email': email.trim(),
      'nickname': nickname.trim(),
      'password': password,
    });
  }

  Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    final response = await _dio.post(path, data: body);
    _token = response.data['token'] as String;
    _user = Map<String, dynamic>.from(response.data['user'] as Map);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('clean_plate_token', _token!);
    await preferences.setString('clean_plate_user', jsonEncode(_user));
    notifyListeners();
  }

  Future<void> signOut() async {
    final token = _token;
    if (token != null) {
      try {
        await _dio.post(
          '/api/auth/logout',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
      } catch (_) {}
    }
    final preferences = await SharedPreferences.getInstance();
    await _clearSession(preferences);
    notifyListeners();
  }

  Future<void> _clearSession(SharedPreferences preferences) async {
    _token = null;
    _user = null;
    await preferences.remove('clean_plate_token');
    await preferences.remove('clean_plate_user');
  }
}
