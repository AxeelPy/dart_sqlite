part of '../dart_sqldb.dart';

/// Exposes the in-memory [BTree] to the dart_sqldb DevTools extension
/// through VM service extensions. Only active in debug mode.
sealed class _DevTools {
  static const getBTreeMethod = "ext.dart_sqldb.getBTree";

  static bool _registered = false;

  static void register() {
    if (!kDebugMode || _registered) return;
    _registered = true;

    developer.registerExtension(getBTreeMethod, (method, params) async {
      try {
        final payload = {
          "tables": {
            for (final MapEntry(key: tableName, value: entries) in BTree.tree.entries)
              tableName: {
                "primary": Tables.get(tableName)?.primary?.name,
                "fields": [
                  for (final field in Tables.get(tableName)?.fields ?? <DBTableField>[]) field.name
                ],
                "rows": [
                  for (final MapEntry(key: id, value: entry) in entries.entries)
                    {"key": id, "value": entry.value}
                ],
              }
          }
        };
        return developer.ServiceExtensionResponse.result(
          // Fall back to toString() for values JSON cannot encode (DateTime, Uint8List, ...)
          jsonEncode(payload, toEncodable: (value) => value.toString()),
        );
      } catch (e) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.extensionError,
          e.toString(),
        );
      }
    });
  }
}
