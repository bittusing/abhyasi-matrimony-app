import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'storage_service.dart';
import '../config/api_config.dart';

/// Something went wrong with a request. [toString] is a message that can be shown to the member.
class ApiException implements Exception {
  final String message;

  /// null when the server could not be reached
  final int? statusCode;

  /// The `err` part of the answer, when the server sent more than a message
  final dynamic details;

  ApiException(this.message, {this.statusCode, this.details});

  bool get isOffline => statusCode == null;

  @override
  String toString() => message;
}

class ApiClient {
  static const Duration _timeout = Duration(seconds: 25);
  static const Duration _uploadTimeout = Duration(minutes: 2);

  /// One connection for the whole app: opening a new one for every request is slow.
  static final http.Client _http = http.Client();

  /// Called when the server no longer accepts the login.
  static void Function()? onUnauthorized;

  final StorageService _storageService = StorageService();

  Uri _url(String path) =>
      Uri.parse('${ApiConfig.apiBaseUrl}${path.startsWith('/') ? path : '/$path'}');

  Future<T> request<T>({
    required String path,
    required String method,
    Map<String, dynamic>? body,
    T Function(dynamic json)? fromJson,
    String? token,
  }) async {
    final request = http.Request(method.toUpperCase(), _url(path));
    request.headers['Content-Type'] = 'application/json';
    if (body != null) request.body = jsonEncode(body);
    return _send(request, _timeout, fromJson, token);
  }

  Future<T> _send<T>(http.BaseRequest request, Duration timeout,
      T Function(dynamic json)? fromJson, String? token) async {
    final savedToken = token ?? await _storageService.getToken();
    if (savedToken != null) {
      request.headers['Authorization'] = 'Bearer $savedToken';
    }

    final http.Response response;
    try {
      response = await (() async =>
          http.Response.fromStream(await _http.send(request)))()
          .timeout(timeout);
    } on TimeoutException {
      throw ApiException('The server is taking too long. Please try again.');
    } catch (_) {
      throw ApiException(
          'No internet connection. Please check your network and try again.');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.statusCode == 204 || response.body.isEmpty) {
        return null as T;
      }
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      return fromJson != null ? fromJson(json) : json as T;
    }
    // A temporary token (password reset) must not end the normal login.
    if (response.statusCode == 401 && token == null && savedToken != null) {
      onUnauthorized?.call();
    }
    throw _errorOf(response);
  }

  ApiException _errorOf(http.Response response) {
    String? message;
    dynamic details;
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      details = data['err'];
      message = (details is String
              ? details
              : details is Map
                  ? details['msg']
                  : null) ??
          data['message'] ??
          data['error'];
    } catch (_) {
      // Not JSON, for example an error page of the web server
    }
    return ApiException(
      message ?? 'Something went wrong. Please try again.',
      statusCode: response.statusCode,
      details: details,
    );
  }

  Future<T> get<T>(String path, {T Function(dynamic json)? fromJson}) =>
      request<T>(path: path, method: 'GET', fromJson: fromJson);

  Future<T> post<T>(String path,
          {Map<String, dynamic>? body,
          T Function(dynamic json)? fromJson,
          String? token}) =>
      request<T>(
          path: path,
          method: 'POST',
          body: body,
          fromJson: fromJson,
          token: token);

  Future<T> put<T>(String path,
          {Map<String, dynamic>? body, T Function(dynamic json)? fromJson}) =>
      request<T>(path: path, method: 'PUT', body: body, fromJson: fromJson);

  Future<T> patch<T>(String path,
          {Map<String, dynamic>? body, T Function(dynamic json)? fromJson}) =>
      request<T>(path: path, method: 'PATCH', body: body, fromJson: fromJson);

  Future<T> delete<T>(String path,
          {Map<String, dynamic>? body, T Function(dynamic json)? fromJson}) =>
      request<T>(path: path, method: 'DELETE', body: body, fromJson: fromJson);

  // Multipart upload for images
  Future<T> uploadFile<T>({
    required String path,
    required File file,
    required String fieldName,
    Map<String, String>? additionalFields,
    T Function(dynamic json)? fromJson,
  }) async {
    final name = file.path.split('/').last;
    final extension = name.split('.').last.toLowerCase();
    final request = http.MultipartRequest('POST', _url(path))
      ..files.add(await http.MultipartFile.fromPath(
        fieldName,
        file.path,
        filename: name,
        contentType: MediaType(
            'image', const ['png', 'webp'].contains(extension) ? extension : 'jpeg'),
      ))
      ..fields.addAll(additionalFields ?? const {});
    return _send(request, _uploadTimeout, fromJson, null);
  }
}
