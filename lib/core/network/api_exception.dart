import 'dart:io';

import 'package:dio/dio.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

class NetworkException extends ApiException {
  const NetworkException(super.message, {super.cause});
}

class ParseException extends ApiException {
  const ParseException(super.message, {super.cause});
}

NetworkException networkExceptionFor(String action, DioException error) {
  if (_isSiteProtectionChallenge(error)) {
    return NetworkException(
      '$action被站点防护拦截，请先用内置网页登录或手动导入浏览器 Cookie 后重试',
      cause: error,
    );
  }

  final statusCode = error.response?.statusCode;
  if (statusCode != null) {
    return NetworkException('$action失败，HTTP $statusCode', cause: error);
  }

  return NetworkException('$action失败，请检查网络连接', cause: error);
}

bool _isSiteProtectionChallenge(DioException error) {
  final response = error.response;
  if (response == null) {
    return false;
  }

  final statusCode = response.statusCode;
  final server = response.headers.value(HttpHeaders.serverHeader) ?? '';
  final cfMitigated = response.headers.value('cf-mitigated') ?? '';
  final body = response.data?.toString().toLowerCase() ?? '';
  return statusCode == 403 &&
      (cfMitigated.toLowerCase().contains('challenge') ||
          server.toLowerCase().contains('cloudflare') ||
          body.contains('challenge-platform') ||
          body.contains('cloudflare'));
}

DateTime? parseHttpDate(String value) {
  if (value.isEmpty) {
    return null;
  }

  try {
    return HttpDate.parse(value);
  } on HttpException {
    return _parseIsoDate(value);
  } on FormatException {
    return _parseIsoDate(value);
  }
}

DateTime? _parseIsoDate(String value) {
  try {
    return DateTime.parse(value);
  } on FormatException {
    return null;
  }
}
