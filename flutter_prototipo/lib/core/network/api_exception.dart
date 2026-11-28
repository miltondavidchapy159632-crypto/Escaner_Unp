import 'package:dio/dio.dart';

/// Error legible de la API, sin exponer detalles internos de Dio.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.details});

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? details;

  factory ApiException.fromDio(DioException error) {
    final response = error.response;
    final data = response?.data;
    final statusCode = response?.statusCode;

    if (data is Map<String, dynamic>) {
      final detail = data['detail'] ?? data['non_field_errors'];
      if (detail != null) {
        return ApiException(
          _texto(detail),
          statusCode: statusCode,
          details: data,
        );
      }

      for (final entry in data.entries) {
        if (entry.value is List && (entry.value as List).isNotEmpty) {
          return ApiException(
            _texto(entry.value),
            statusCode: statusCode,
            details: data,
          );
        }
        if (entry.value is String && (entry.value as String).isNotEmpty) {
          return ApiException(
            entry.value as String,
            statusCode: statusCode,
            details: data,
          );
        }
      }
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return ApiException(
        'La conexión con el servidor tardó demasiado. Intente nuevamente.',
        statusCode: statusCode,
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return ApiException(
        'No se pudo conectar con el servidor. Verifique su red y que la API esté encendida.',
        statusCode: statusCode,
      );
    }

    return ApiException(
      statusCode == 401
          ? 'Su sesión expiró o las credenciales no son válidas.'
          : 'Ocurrió un error al comunicarse con el servidor.',
      statusCode: statusCode,
    );
  }

  static String _texto(Object? value) {
    if (value is String) return value;
    if (value is List) {
      return value.map(_texto).where((e) => e.isNotEmpty).join(' ');
    }
    if (value is Map) {
      return value.values.map(_texto).where((e) => e.isNotEmpty).join(' ');
    }
    return value?.toString() ?? '';
  }

  @override
  String toString() => message;
}
