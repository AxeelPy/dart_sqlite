import 'package:dart_sqldb/dart_sqldb.dart';
import 'package:intl/intl.dart';

String _formatTime(DateTime date) {
  return DateFormat.Hms().format(date);
}

/// Database Registry Entry\
/// Helper to debug
class DBRgyEntry {
  DBRgyEntry(
    this.time,
    this.type,
    this.table,
    this.sql,
  );

  final DateTime time;
  final CRUD type;
  final DBTable table;
  final String? sql;

  String format() => "[${_formatTime(time)}] $table: ${type.name} - $sql";

  @override
  String toString() => "DB Registry Entry: ${format()}";
}