import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._service) {
    _sub = _service.authStateChanges().listen((user) {
      _user = user;
      _loading = false;
      notifyListeners();
    });
  }

  final AuthService _service;
  StreamSubscription<User?>? _sub;
  User? _user;
  bool _loading = true;

  User? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get isLoading => _loading;
  AuthService get service => _service;

  Future<void> signOut() async {
    await _service.signOut();
  }

  Future<void> updateProfile({required String displayName}) async {
    await _service.updateDisplayName(displayName);
    _user = _service.currentUser;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
