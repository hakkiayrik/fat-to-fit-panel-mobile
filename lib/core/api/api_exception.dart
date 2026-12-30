class ApiException implements Exception {
  const ApiException(this.message, {this.status, this.errors = const {}});

  final String message;
  final int? status;
  final Map<String, dynamic> errors;

  /// Backend'in makine tarafından okunan hata kodu (`demo_closed`, `tenant_suspended`...).
  String? get code => errors['code'] as String?;

  @override
  String toString() => message;
}
