/// Error raised by the TerraPulse and OpenPlantbook HTTP clients.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.uri});

  /// Human-readable description of the failure.
  final String message;

  /// HTTP status code, or `null` when the request never reached the server
  /// (no connection, DNS failure, timeout).
  final int? statusCode;

  /// Request URI that failed, if known.
  final Uri? uri;

  /// `true` when the device is offline or the server could not be reached.
  bool get isNetworkError => statusCode == null;

  /// `true` for `401 Unauthorized` responses.
  bool get isUnauthorized => statusCode == 401;

  /// `true` for `404 Not Found` responses.
  bool get isNotFound => statusCode == 404;

  @override
  String toString() {
    final status = statusCode == null ? 'network error' : 'HTTP $statusCode';
    return 'ApiException($status): $message${uri == null ? '' : ' [$uri]'}';
  }
}
