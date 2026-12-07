import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

/// Thin wrapper around [http.Client] that sends requests with a timeout,
/// decodes JSON responses and converts every failure into an [ApiException].
class JsonHttpClient {
  JsonHttpClient({
    required String baseUrl,
    required this._timeout,
    http.Client? httpClient,
  }) : _baseUri = Uri.parse(baseUrl),
       _http = httpClient ?? http.Client();

  final Uri _baseUri;
  final Duration _timeout;
  final http.Client _http;

  /// Builds an absolute URI from path [segments] (each segment is URL-encoded)
  /// and optional [queryParameters].
  Uri buildUri(
    List<String> segments, {
    Map<String, String>? queryParameters,
    bool trailingSlash = false,
  }) {
    final baseSegments = _baseUri.pathSegments.where((s) => s.isNotEmpty);
    return _baseUri.replace(
      pathSegments: [...baseSegments, ...segments, if (trailingSlash) ''],
      queryParameters: (queryParameters == null || queryParameters.isEmpty)
          ? null
          : queryParameters,
    );
  }

  /// Sends a GET request and returns the decoded JSON body.
  Future<Object?> getJson(Uri uri, {Map<String, String>? headers}) {
    return _send(
      uri,
      () =>
          _http.get(uri, headers: {'Accept': 'application/json', ...?headers}),
    );
  }

  /// Sends a form-encoded POST request and returns the decoded JSON body.
  Future<Object?> postForm(
    Uri uri,
    Map<String, String> body, {
    Map<String, String>? headers,
  }) {
    return _send(
      uri,
      () => _http.post(
        uri,
        headers: {'Accept': 'application/json', ...?headers},
        body: body,
      ),
    );
  }

  /// Closes the underlying HTTP client.
  void close() => _http.close();

  Future<Object?> _send(
    Uri uri,
    Future<http.Response> Function() request,
  ) async {
    final http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException {
      throw ApiException('Request timed out.', uri: uri);
    } on SocketException catch (e) {
      throw ApiException('Could not reach the server: ${e.message}', uri: uri);
    } on http.ClientException catch (e) {
      throw ApiException('Connection failed: ${e.message}', uri: uri);
    }

    final body = utf8.decode(response.bodyBytes);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        _errorMessage(body) ?? 'Request failed.',
        statusCode: response.statusCode,
        uri: uri,
      );
    }

    if (body.isEmpty) {
      return null;
    }

    try {
      return jsonDecode(body);
    } on FormatException {
      throw ApiException(
        'Server returned invalid JSON.',
        statusCode: response.statusCode,
        uri: uri,
      );
    }
  }

  /// Extracts FastAPI's `detail` or a generic `error` message if present.
  String? _errorMessage(String body) {
    if (body.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'] ?? decoded['error'];
        if (detail != null) {
          return detail.toString();
        }
      }
    } on FormatException {
      // Not JSON; fall back to the raw body below.
    }
    return body.length > 200 ? body.substring(0, 200) : body;
  }
}
