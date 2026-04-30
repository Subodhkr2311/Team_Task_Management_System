import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiClient {
  ApiClient({String? baseUrl})
      : _baseUrl = (baseUrl ??
                const String.fromEnvironment('API_BASE_URL',
                    defaultValue: 'http://localhost:8000'))
            .replaceAll(RegExp(r'/+$'), '');

  final String _baseUrl;
  final http.Client _http = http.Client();

  Future<Map<String, String>> _headers() async {
    final user = FirebaseAuth.instance.currentUser;
    final token = user == null ? null : await user.getIdToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl/api$path');

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
  }) async {
    final headers = await _headers();
    http.Response res;
    try {
      switch (method) {
        case 'GET':
          res = await _http.get(_uri(path), headers: headers);
          break;
        case 'POST':
          res = await _http.post(
            _uri(path),
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
          break;
        case 'PATCH':
          res = await _http.patch(
            _uri(path),
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
          break;
        case 'DELETE':
          res = await _http.delete(_uri(path), headers: headers);
          break;
        default:
          throw StateError('Unsupported method: $method');
      }
    } on TimeoutException {
      throw const ApiException(0, 'Request timed out. Please try again.');
    } catch (e) {
      throw ApiException(0, 'Network error: $e');
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(res.body);
    }

    String detail = 'Request failed (${res.statusCode})';
    try {
      final data = jsonDecode(res.body);
      if (data is Map && data['detail'] != null) {
        detail = data['detail'].toString();
      }
    } catch (_) {}
    throw ApiException(res.statusCode, detail);
  }

  Future<dynamic> get(String path) => _request('GET', path);
  Future<dynamic> post(String path, {Object? body}) => _request('POST', path, body: body);
  Future<dynamic> patch(String path, {Object? body}) => _request('PATCH', path, body: body);
  Future<dynamic> delete(String path) => _request('DELETE', path);
}
