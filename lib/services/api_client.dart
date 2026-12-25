import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/app_config.dart';
import 'session_store.dart';

/// A failed API call, with the backend's human-readable message when it has one.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code, this.details});

  final String message;
  final int? statusCode;
  final String? code;

  /// Either a Map (e.g. PLAN_UPGRADE_REQUIRED) or a List of field errors
  /// (VALIDATION_ERROR), depending on the endpoint.
  final Object? details;

  /// [details] when the API returned an object (subscription/plan errors…).
  Map<String, dynamic>? get detailsMap =>
      details is Map ? Map<String, dynamic>.from(details as Map) : null;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Thin JSON client for the Lamsa API.
///
/// Handles the `{ data }` / `{ data, meta }` envelope, bearer tokens, and a
/// single transparent refresh when an access token has expired.
class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
    : _http = httpClient ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  static const _timeout = Duration(seconds: 15);

  final http.Client _http;
  final String _baseUrl;

  String? _accessToken;
  String? _refreshToken;

  /// Incremented whenever tokens are replaced or cleared, so an in-flight
  /// refresh or request started for an older session never resurrects it.
  int _authGeneration = 0;
  final StreamController<void> _sessionExpired =
      StreamController<void>.broadcast();

  bool get isAuthenticated => _accessToken != null;

  /// Emits once when a refresh attempt proves the session is dead; the root
  /// auth gate listens and returns the user to the sign-in screen.
  Stream<void> get sessionExpired => _sessionExpired.stream;

  /// Current bearer token; used for the short-lived realtime ticket request
  /// and never placed in a WebSocket URL.
  String? get accessToken => _accessToken;

  String? get refreshToken => _refreshToken;

  void setTokens({required String accessToken, required String refreshToken}) {
    _authGeneration++;
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    unawaited(
      SessionStore.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      ),
    );
  }

  /// Restores the tokens saved on this device. Returns false when signed out.
  Future<bool> restoreTokens() async {
    final stored = await SessionStore.load();
    if (stored == null) return false;
    _accessToken = stored.accessToken;
    _refreshToken = stored.refreshToken;
    return true;
  }

  void clearTokens() {
    _authGeneration++;
    _accessToken = null;
    _refreshToken = null;
    unawaited(SessionStore.clear());
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool auth = false,
  }) => _send('GET', path, query: query, auth: auth);

  Future<Map<String, dynamic>> post(
    String path, {
    Object? body,
    bool auth = false,
  }) => _send('POST', path, body: body, auth: auth);

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? body,
    bool auth = false,
  }) => _send('PATCH', path, body: body, auth: auth);

  Future<Map<String, dynamic>> put(
    String path, {
    Object? body,
    bool auth = false,
  }) => _send('PUT', path, body: body, auth: auth);

  Future<Map<String, dynamic>> delete(String path, {bool auth = false}) =>
      _send('DELETE', path, auth: auth);

  /// Multipart upload (salon photos). Retries once after a token refresh.
  Future<Map<String, dynamic>> upload(
    String path, {
    required String field,
    required List<int> bytes,
    required String filename,
    String? contentType,
    Map<String, String> fields = const {},
    bool auth = true,
    bool allowRefresh = true,
  }) async {
    final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl$path'));
    request.headers['Accept'] = 'application/json';
    final tokenUsed = auth ? _accessToken : null;
    if (tokenUsed != null) {
      request.headers['Authorization'] = 'Bearer $tokenUsed';
    }
    request.fields.addAll(fields);
    request.files.add(
      http.MultipartFile.fromBytes(
        field,
        bytes,
        filename: filename,
        contentType: contentType == null ? null : MediaType.parse(contentType),
      ),
    );

    http.StreamedResponse response;
    String body;
    try {
      // Use the shared client (not request.send(), which creates a new client
      // per call) and read the body under the same timeout so a stalled
      // upload cannot hang forever.
      response = await _http
          .send(request)
          .timeout(const Duration(seconds: 45));
      body = await response.stream
          .bytesToString()
          .timeout(const Duration(seconds: 45));
    } on TimeoutException {
      throw const ApiException('Le serveur met trop de temps à répondre.');
    } on http.ClientException {
      throw const ApiException('Impossible de joindre le serveur Lamsa.');
    }

    if (response.statusCode == 401 && auth && allowRefresh) {
      final current = _accessToken;
      if (current != null && current != tokenUsed) {
        return upload(
          path,
          field: field,
          bytes: bytes,
          filename: filename,
          contentType: contentType,
          fields: fields,
          auth: auth,
          allowRefresh: false,
        );
      }
      if (_refreshToken != null && await _refresh()) {
        return upload(
          path,
          field: field,
          bytes: bytes,
          filename: filename,
          contentType: contentType,
          fields: fields,
          auth: auth,
          allowRefresh: false,
        );
      }
    }

    Map<String, dynamic> decoded = const {};
    if (body.isNotEmpty) {
      try {
        final value = jsonDecode(body);
        decoded = value is Map<String, dynamic> ? value : {'data': value};
      } catch (_) {}
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }
    throw _errorFrom(decoded, response.statusCode);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool auth = false,
    bool allowRefresh = true,
    Map<String, String>? headersOverride,
  }) async {
    final uri = Uri.parse('$_baseUrl$path')
        .replace(queryParameters: query?.isEmpty ?? true ? null : query);
    final tokenUsed = auth ? _accessToken : null;
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (tokenUsed != null) 'Authorization': 'Bearer $tokenUsed',
      ...?headersOverride,
    };

    http.Response response;
    try {
      final encoded = body == null ? null : jsonEncode(body);
      response = await switch (method) {
        'GET' => _http.get(uri, headers: headers),
        'POST' => _http.post(uri, headers: headers, body: encoded),
        'PATCH' => _http.patch(uri, headers: headers, body: encoded),
        'PUT' => _http.put(uri, headers: headers, body: encoded),
        'DELETE' => _http.delete(uri, headers: headers),
        _ => throw ArgumentError('Unsupported method $method'),
      }.timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('Le serveur met trop de temps à répondre.');
    } on http.ClientException {
      throw const ApiException('Impossible de joindre le serveur Lamsa.');
    } catch (error) {
      if (error is ApiException) rethrow;
      throw ApiException('Connexion impossible : $error');
    }

    if (response.statusCode == 401 && auth && allowRefresh) {
      final current = _accessToken;
      if (current != null && current != tokenUsed) {
        // Another request already refreshed (or changed) the token: retry
        // once with the new one instead of rotating the refresh token again.
        return _send(
          method,
          path,
          query: query,
          body: body,
          auth: auth,
          allowRefresh: false,
          headersOverride: headersOverride,
        );
      }
      if (_refreshToken != null && await _refresh()) {
        return _send(
          method,
          path,
          query: query,
          body: body,
          auth: auth,
          allowRefresh: false,
          headersOverride: headersOverride,
        );
      }
    }

    final decoded = _decode(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }
    throw _errorFrom(decoded, response.statusCode);
  }

  ApiException _errorFrom(Map<String, dynamic> decoded, int statusCode) {
    final error = decoded['error'];
    var message = error is Map && error['message'] is String
        ? error['message'] as String
        : 'Une erreur est survenue ($statusCode).';
    final rawDetails = error is Map ? error['details'] : null;
    // FastAPI validation errors carry a generic message; show the specific
    // field messages (e.g. "Numéro marocain invalide") instead.
    if (error is Map &&
        error['code'] == 'VALIDATION_ERROR' &&
        rawDetails is List) {
      final messages = <String>[];
      for (final item in rawDetails) {
        if (item is Map && item['message'] is String) {
          final text = (item['message'] as String).trim();
          if (text.isNotEmpty && !messages.contains(text)) {
            messages.add(text);
          }
        }
      }
      if (messages.isNotEmpty) message = messages.take(3).join('\n');
    }
    return ApiException(
      message,
      statusCode: statusCode,
      code: error is Map ? error['code'] as String? : null,
      details: rawDetails,
    );
  }

  Map<String, dynamic> _decode(http.Response response) {
    if (response.bodyBytes.isEmpty) return const {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : {'data': decoded};
    } catch (_) {
      return const {};
    }
  }

  /// Exchanges the refresh token. Returns false when the session is dead or
  /// could not be refreshed right now.
  Future<bool> _refresh() {
    // Serialize refreshes: when the access token expires, several requests
    // arrive with 401 at once. Sharing a single in-flight refresh prevents the
    // backend's rotating (single-use) refresh tokens from being consumed
    // concurrently, which would otherwise revoke the whole session family.
    final inProgress = _refreshInProgress;
    if (inProgress != null) return inProgress;
    final future = _doRefresh().whenComplete(() => _refreshInProgress = null);
    _refreshInProgress = future;
    return future;
  }

  Future<bool>? _refreshInProgress;

  void _expireSession() {
    clearTokens();
    if (!_sessionExpired.isClosed) _sessionExpired.add(null);
  }

  Future<bool> _doRefresh() async {
    final token = _refreshToken;
    if (token == null) return false;
    final generation = _authGeneration;
    try {
      final response = await _http
          .post(
            Uri.parse('$_baseUrl/auth/refresh'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'refreshToken': token}),
          )
          .timeout(_timeout);
      // The user signed out (or logged into another account) while the refresh
      // was in flight: never write the rotated tokens back.
      if (_authGeneration != generation) return false;
      final status = response.statusCode;
      if (status == 401 || status == 403) {
        _expireSession();
        return false;
      }
      if (status < 200 || status >= 300) {
        // 429/5xx are transient: keep the stored session for a later retry.
        return false;
      }
      final data = _decode(response)['data'];
      if (data is! Map || data['accessToken'] is! String) {
        return false;
      }
      _accessToken = data['accessToken'] as String;
      final rotated = data['refreshToken'];
      if (rotated is String) _refreshToken = rotated;
      // Keep the rotated refresh token durable before the app can stop; an
      // unawaited write can leave a stale token after a crash and kill the
      // session on the next refresh.
      await SessionStore.saveTokens(
        accessToken: _accessToken!,
        refreshToken: _refreshToken!,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Single client shared by the auth, catalogue and booking code.
final apiClient = ApiClient();
