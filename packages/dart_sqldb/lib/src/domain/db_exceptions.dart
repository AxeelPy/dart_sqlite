part of '../../dart_sqldb.dart';

class DBException implements Exception {
  final String message;
  final int code;

  DBException(this.message, this.code);

  @override
  String toString() => "DBException - $message";
}

class DBClosedException extends DBException {
  DBClosedException(String message) : super(message, 1);
}

class DBInvalidFieldException extends DBException {
  DBInvalidFieldException(String message) : super(message, 2);
}