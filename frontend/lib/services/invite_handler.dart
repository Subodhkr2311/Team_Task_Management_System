// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'package:flutter/material.dart';

import '../providers/projects_provider.dart';
import 'api_client.dart';
import 'auth_service.dart';

final GlobalKey<ScaffoldMessengerState> rootMessenger =
    GlobalKey<ScaffoldMessengerState>();

class InviteHandler {
  static bool _running = false;
  static final Set<String> _processedTokens = {};

  static Future<void> handle({
    required AuthService authService,
    required ApiClient api,
    required ProjectsProvider projects,
  }) async {
    if (_running) return;
    final uri = Uri.base;
    final token = uri.queryParameters['invite'];
    if (token == null || token.isEmpty) return;
    if (_processedTokens.contains(token)) return;

    _running = true;
    final emailFromUrl = uri.queryParameters['email']?.toLowerCase();
    final fullUrl = html.window.location.href;
    final isLink = authService.isSignInLink(fullUrl);
    var cleanUrl = false;

    try {
      // If signed in as the WRONG user but the URL is an email-link,
      // sign out and re-sign in as the invitee.
      final currentEmail = authService.currentUser?.email?.toLowerCase();
      if (currentEmail != null &&
          emailFromUrl != null &&
          currentEmail != emailFromUrl) {
        if (isLink) {
          await authService.signOut();
          // Allow the auth state stream to settle.
          await Future<void>.delayed(const Duration(milliseconds: 200));
        } else {
          _showSnack(
            'You are signed in as $currentEmail, but this invite is for $emailFromUrl. Sign out and click the email link again.',
            isError: true,
          );
          _processedTokens.add(token);
          cleanUrl = true;
          return;
        }
      }

      if (authService.currentUser == null && isLink) {
        if (emailFromUrl == null || emailFromUrl.isEmpty) {
          _showSnack(
            'Invite link is missing the email parameter. Ask the inviter to resend.',
            isError: true,
          );
          _processedTokens.add(token);
          cleanUrl = true;
          return;
        }
        try {
          await authService.completeSignInWithEmailLink(
            email: emailFromUrl,
            emailLink: fullUrl,
          );
        } catch (e) {
          _showSnack('Could not sign in via the invite link: $e',
              isError: true);
          _processedTokens.add(token);
          cleanUrl = true;
          return;
        }
      }

      if (authService.currentUser == null) {
        // Wait for the user to sign in. Don't mark as processed.
        return;
      }

      try {
        await api.post('/invites/$token/accept', body: const {});
        await projects.load();
        _showSnack('You have joined the project.');
        _processedTokens.add(token);
        cleanUrl = true;
      } on ApiException catch (e) {
        _showSnack(e.message, isError: true);
        _processedTokens.add(token);
        cleanUrl = true;
      }
    } finally {
      if (cleanUrl) _cleanUrl();
      _running = false;
    }
  }

  static void _showSnack(String message, {bool isError = false}) {
    final messenger = rootMessenger.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : null,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  static void _cleanUrl() {
    try {
      html.window.history.replaceState(null, '', '/');
    } catch (_) {}
  }
}
