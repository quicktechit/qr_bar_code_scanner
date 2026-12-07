import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Base URL of the Python backend. Override at build time:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com/api/v1
/// (10.0.2.2 is the host machine as seen from the Android emulator.)
const String kApiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://192.168.0.134:8000/api/v1');

class ApiException implements Exception {
  ApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;

  bool get isUnauthorized => statusCode == 401;
  bool get isNetwork => statusCode == 0;

  @override
  String toString() => message;
}

/// Minimal JSON client. Attaches the access token and transparently refreshes it once on a 401.
class ApiClient {
  ApiClient({
    required this.readAccess,
    required this.readRefresh,
    required this.saveTokens,
    required this.onSessionExpired,
    http.Client? client,
  }) : _http = client ?? http.Client();

  final http.Client _http;
  final Future<String?> Function() readAccess;
  final Future<String?> Function() readRefresh;
  final Future<void> Function(String access, String refresh) saveTokens;
  final Future<void> Function() onSessionExpired;

  Future<bool>? _refreshing; // collapse parallel refreshes into one request

  Future<dynamic> get(String path, {Map<String, String>? query, bool auth = true}) =>
      _send('GET', path, query: query, auth: auth);

  Future<dynamic> post(String path, {Object? body, bool auth = true}) => _send('POST', path, body: body, auth: auth);

  Future<dynamic> put(String path, {Object? body}) => _send('PUT', path, body: body);

  Future<dynamic> patch(String path, {Object? body}) => _send('PATCH', path, body: body);

  Future<dynamic> delete(String path, {Map<String, String>? query, Object? body}) =>
      _send('DELETE', path, query: query, body: body);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool auth = true,
    bool retried = false,
  }) async {
    final uri = Uri.parse('$kApiBaseUrl$path').replace(queryParameters: query);
    final headers = <String, String>{'Content-Type': 'application/json', 'Accept': 'application/json'};
    if (auth) {
      final token = await readAccess();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }

    http.Response res;
    try {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) req.body = jsonEncode(body);
      res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 20)));
    } on TimeoutException {
      throw ApiException(0, 'Request timed out. Check your connection.');
    } catch (_) {
      throw ApiException(0, 'Cannot reach the server. Check your connection.');
    }

    if (res.statusCode == 401 && auth && !retried) {
      if (await _tryRefresh()) {
        return _send(method, path, query: query, body: body, auth: auth, retried: true);
      }
      await onSessionExpired();
      throw ApiException(401, 'Session expired. Please sign in again.');
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(utf8.decode(res.bodyBytes));
    }
    throw ApiException(res.statusCode, _extractMessage(res));
  }

  Future<bool> _tryRefresh() {
    final inFlight = _refreshing;
    if (inFlight != null) return inFlight;
    final f = _doRefresh().whenComplete(() => _refreshing = null);
    _refreshing = f;
    return f;
  }

  Future<bool> _doRefresh() async {
    final refresh = await readRefresh();
    if (refresh == null) return false;
    try {
      final res = await _http
          .post(
            Uri.parse('$kApiBaseUrl/auth/refresh'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refresh_token': refresh}),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return false;
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      await saveTokens(j['access_token'] as String, j['refresh_token'] as String);
      return true;
    } catch (_) {
      return false;
    }
  }

  String _extractMessage(http.Response res) {
    try {
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      final d = j is Map ? j['detail'] : null;
      if (d is String) return d;
      if (d is List && d.isNotEmpty) {
        final first = d.first;
        if (first is Map && first['msg'] is String) {
          return (first['msg'] as String).replaceFirst('Value error, ', '');
        }
      }
    } catch (_) {}
    return 'Something went wrong (${res.statusCode}).';
  }
}
