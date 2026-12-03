// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_sqldb/src/domain/db_rgy_entry.dart';
import 'package:dart_sqldb/src/domain/logger.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

part 'src/domain/db_ptr.dart';
part 'src/domain/db_table.dart';
part 'src/domain/db_table_field.dart';
part 'src/domain/db_filters.dart';
part 'src/domain/db_exceptions.dart';
part 'src/db.dart';
part 'src/db_registry.dart';

/// Use this method to pass a `toJson` or `fromJson` as is to the DB Table
T immutableJson<T>(dynamic e) => e as T;

/// Contains field names of every database table
sealed class Tables {
  
  static void registerTable(DBTable table) {
    _values.add(table);
  }

  static void registerTables(List<DBTable> tables) {
    for (final table in tables) {
      _values.add(table);
    }
  }

  static DBTable? get(String tableName) {
    return _values.where((elem) => elem.tableName == tableName).firstOrNull;
  }

  static final List<DBTable> _values = [];
  static List<DBTable> get values => List.unmodifiable(_values);
}
