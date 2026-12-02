

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DBClosedException extends DatabaseException {
  DBClosedException(super.message);

  @override
  int? getResultCode() {
    return 0;
  }

  @override
  Object? get result => throw UnimplementedError();


}