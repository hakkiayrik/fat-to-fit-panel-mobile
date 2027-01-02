import 'package:dio/dio.dart';

import 'api_exception.dart';

typedef Json = Map<String, dynamic>;

/// Panel API istemcisi: `{success, data, message}` zarfını açar, hataları [ApiException] yapar.
class ApiClient {
  ApiClient({required String baseUrl, this.token, this.onSessionExpired, Dio? dio}) : _dio = dio ?? Dio() {
    _dio.options = BaseOptions(
      baseUrl: '$baseUrl/api/v1/panel/',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      listFormat: ListFormat.multiCompatible,
      headers: {'Accept': 'application/json', 'Language': 'tr', if (token != null) 'Authorization': 'Bearer $token'},
    );
  }

  final Dio _dio;
  final String? token;

  /// Oturumu geçersiz kılan yanıtlarda çağrılır (süresi dolmuş token, pasif hesap, askıya alınan kurum).
  final void Function(ApiException error)? onSessionExpired;

  Future<dynamic> get(String path, [Json? query]) => _send(() => _dio.get<dynamic>(path, queryParameters: query));

  Future<dynamic> post(String path, [Object? body]) => _send(() => _dio.post<dynamic>(path, data: body));

  Future<dynamic> put(String path, [Object? body]) => _send(() => _dio.put<dynamic>(path, data: body));

  Future<dynamic> _send(Future<Response<dynamic>> Function() request) async {
    try {
      final body = (await request()).data;
      if (body is Map && body['success'] == true) return body['data'];
      throw const ApiException('Sunucudan beklenmeyen bir yanıt geldi.');
    } on DioException catch (e) {
      final error = _toApiException(e);
      final expired = error.status == 401 || error.code == 'tenant_suspended';
      if (token != null && expired) onSessionExpired?.call(error);
      throw error;
    }
  }

  ApiException _toApiException(DioException e) {
    final response = e.response;
    if (response == null) {
      return const ApiException('Sunucuya ulaşılamadı. Bağlantını kontrol et.');
    }

    final body = response.data is Map ? response.data as Map : const {};
    final errors = body['errors'] is Map ? Json.from(body['errors'] as Map) : <String, dynamic>{};

    // Alan hataları ({"username": ["..."]}) genel mesajdan daha açıklayıcıdır.
    final fieldError = errors.values.whereType<List<dynamic>>().expand((v) => v).firstOrNull;
    final message = body['message'] as String?;

    return ApiException(
      fieldError?.toString() ?? (message != null && message.isNotEmpty ? message : 'İşlem tamamlanamadı.'),
      status: response.statusCode,
      errors: errors,
    );
  }
}
