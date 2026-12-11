import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import 'storage_service.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.code = -1});

  final String message;
  final int code;

  @override
  String toString() => message;
}

class ApiClient {
  static const _authenticatedRequestKey = 'member_authenticated_request';

  ApiClient({
    required this._storage,
    String? baseUrl,
    HttpClientAdapter? httpClientAdapter,
  }) {
    _dio = Dio(
      BaseOptions(
        baseUrl:
            baseUrl ??
            const String.fromEnvironment(
              'API_BASE_URL',
              defaultValue: 'https://210.56.48.107/api',
            ),
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 35),
        sendTimeout: const Duration(seconds: 20),
        headers: const {'Content-Type': 'application/json'},
      ),
    );
    if (httpClientAdapter != null) {
      _dio.httpClientAdapter = httpClientAdapter;
    }
    if (const bool.fromEnvironment('ALLOW_SELF_SIGNED_CERT')) {
      _dio.httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () {
          final client = HttpClient();
          client.badCertificateCallback = (cert, host, port) {
            return host == '210.56.48.107' ||
                host == 'localhost' ||
                host == '127.0.0.1';
          };
          return client;
        },
      );
    }
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.headers['lang'] = _backendLanguage(_storage.localeCode);
          final token = await _storage.readToken();
          final authenticated = token != null && token.isNotEmpty;
          options.extra[_authenticatedRequestKey] = authenticated;
          if (authenticated) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final response = error.response;
          final data = response?.data;
          if (data is Map<String, dynamic>) {
            handler.reject(
              DioException(
                requestOptions: error.requestOptions,
                response: response,
                type: error.type,
                error: ApiException(
                  '${data['msg'] ?? '请求失败'}',
                  code: _asInt(data['code']),
                ),
              ),
            );
            return;
          }
          handler.next(error);
        },
      ),
    );
  }

  late final Dio _dio;
  final StorageService _storage;
  Future<void> Function()? onUnauthorized;
  bool _handlingUnauthorized = false;

  String get baseUrl => _dio.options.baseUrl;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<dynamic>(path, queryParameters: query);
      return _unwrap(response.data, response.requestOptions);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  Future<dynamic> post(String path, {Object? data}) async {
    try {
      final response = await _dio.post<dynamic>(path, data: data);
      return _unwrap(response.data, response.requestOptions);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  Future<void> download(
    String path,
    String savePath, {
    ProgressCallback? onReceiveProgress,
  }) async {
    try {
      await _dio.download(
        path,
        savePath,
        deleteOnError: true,
        onReceiveProgress: onReceiveProgress,
      );
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  Map<String, dynamic> _unwrap(dynamic raw, RequestOptions requestOptions) {
    if (raw is Map<String, dynamic>) {
      final code = _asInt(raw['code']);
      if (code != 0) {
        if (code == 401) {
          _notifyUnauthorized(requestOptions);
        }
        throw ApiException('${raw['msg'] ?? '请求失败'}', code: code);
      }
      final data = raw['data'];
      if (data is Map<String, dynamic>) {
        if (raw['serverTime'] != null && data['serverTime'] == null) {
          return {...data, 'serverTime': raw['serverTime']};
        }
        return data;
      }
      return {
        'data': data,
        if (raw['serverTime'] != null) 'serverTime': raw['serverTime'],
      };
    }
    if (raw is List<dynamic>) {
      return {'data': raw};
    }
    return {'data': raw};
  }

  ApiException _mapError(DioException error) {
    final statusCode = error.response?.statusCode;
    final inner = error.error;
    if (statusCode == 401) {
      _notifyUnauthorized(error.requestOptions);
      final message = inner is ApiException ? inner.message : '登录已失效，请重新登录';
      return ApiException(message, code: 401);
    }
    if (inner is ApiException) return inner;
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return ApiException('网络请求超时，请稍后重试');
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.unknown) {
      return ApiException('网络连接失败，请检查网络');
    }
    return ApiException(error.message ?? '请求失败', code: statusCode ?? -1);
  }

  void _notifyUnauthorized(RequestOptions options) {
    if (options.extra[_authenticatedRequestKey] != true ||
        _handlingUnauthorized) {
      return;
    }
    final handler = onUnauthorized;
    if (handler == null) return;
    _handlingUnauthorized = true;
    unawaited(_runUnauthorizedHandler(handler));
  }

  Future<void> _runUnauthorizedHandler(Future<void> Function() handler) async {
    try {
      await handler();
    } catch (_) {
      // Authentication recovery must not replace the original API error.
    } finally {
      _handlingUnauthorized = false;
    }
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? -1;
  }

  static String _backendLanguage(String localeCode) {
    return switch (localeCode) {
      'zh-CN' || 'zh' => 'zh',
      'zh-TW' => 'tw',
      'en' => 'en',
      _ => 'zh',
    };
  }
}
