import 'dart:io';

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

DateTime? parseHttpDate(String value) {
  if (value.isEmpty) {
    return null;
  }

  try {
    return HttpDate.parse(value);
  } on FormatException {
    try {
      return DateTime.parse(value);
    } on FormatException {
      return null;
    }
  }
}
