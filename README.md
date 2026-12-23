# dart_sqldb

A typed SQLite layer for Flutter. You describe tables as Dart classes; `dart_sqldb`
creates the schema, encodes and decodes values, resolves foreign keys into nested
models, and answers most reads from an in-memory cache instead of SQLite.

> Status: early development (`0.0.1`). The API can still change.

## Why

Raw `sqflite` returns `List<Map<String, Object?>>`. Every query then needs manual
parsing, manual joins and manual type conversion. `dart_sqldb` moves that work into
the table definition, so a query returns ready-to-use models:

```dart
final drivers = await iDriver.query(
  where: [iDriver.hasRegistry.equalTo(true)],
);
// List<Driver>, each with its Municipality already resolved
```

## Features

- **Tables as Dart classes.** Extend `DBTable<Model>` and declare `DBTableField`s with
  types (`string`, `integer`, `double`, `boolean`, `datetime`, `enumerator`, `list`,
  `map`, `object`) and constraints (`primary`, `unique`, `notNull`, `foreignKey`).
  `DB.init()` creates the tables and validates the field definitions.
- **Typed CRUD.** `query`, `insert`, `bulkInsert`, `update`, `put` (upsert),
  `bulkPut` and `delete`, plus `rawQuery` when you need plain SQL.
- **Chainable filters.** Build `WHERE` clauses from fields:
  `field.lessThan(1300).greaterThanOrEqual(800)`, `isNull()`, `between()`, `any([...])`,
  `not()`, `or()`. Filters in the same list are combined with `AND`.
- **Foreign keys resolved automatically.** A `foreignKey` field with a `DBPtr` is
  stored as an id, but returned as the referenced model. Missing referenced rows are
  inserted on write, and circular references are detected.
- **In-memory BTree cache.** Every table with a primary key is mirrored in memory.
  Filters are compiled once and evaluated against the cache, and the cache follows
  inserts, updates, deletes and cascading foreign keys.
- **Cross-platform.** Uses `sqflite` on Android/iOS, `sqflite_common_ffi` on
  Windows/macOS/Linux and `sqflite_common_ffi_web` on the web.
- **DevTools extension.** Inspect the BTree cache of a running debug app in a table.

## Quick start

### 1. Add the dependency

The package lives in a subfolder of this repository, so point pub at it with `path`:

```yaml
dependencies:
  dart_sqldb:
    git:
      url: https://github.com/AxeelPy/dart_sqlite.git
      ref: master
      path: packages/dart_sqldb
```

### 2. Declare a table

```dart
final iMunicipality = _IMunicipality();

class _IMunicipality extends DBTable<Municipality> {
  final id   = DBTableField("id",   types: [FieldAttrs.integer, FieldAttrs.primary]);
  final name = DBTableField("name", types: [FieldAttrs.string, FieldAttrs.unique]);

  @override
  get fields => [id, name];

  @override
  get modelFromJson => Municipality.fromJson;

  @override
  String get tableName => "Municipality";
}
```

A foreign key takes the referenced model as type parameter and a pointer to the
referenced field. Its column name must start with `id`:

```dart
final municipality = DBTableField<Municipality>(
  "idMunicipality",
  types: [FieldAttrs.foreignKey, FieldAttrs.notNull],
  ptr: DBPtr(iMunicipality, iMunicipality.id),
);
```

### 3. Register and initialize

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  registerTables([iMunicipality, iDriver, iPerson]);
  await DB.init(); // opens the database, creates tables, fills the BTree cache

  runApp(const MyApp());
}
```

### 4. Use it

```dart
await iDriver.insert(driver.toJson());

final someDrivers = await iDriver.query(where: [
  iDriver.idDriver.between(1, 5),
  iDriver.licensePlate.isNotNull(),
]);

await iDriver.delete(where: [iDriver.idDriver.equalTo(3)]);
```

See [packages/dart_sqldb/example](packages/dart_sqldb/example) for a complete app.

## DevTools extension

In debug mode, `DB.init()` registers the `ext.dart_sqldb.getBTree` service extension.
Run your app in debug mode, open DevTools and enable the **dart_sqldb** tab: it lists
every cached table with its row count and shows the rows in a filterable table.

## Repository layout

```
packages/
  dart_sqldb/                      the package
    lib/                           public API (dart_sqldb.dart) and implementation
    example/                       demo Flutter app
    extension/devtools/            compiled DevTools extension and its config.yaml
  dart_sqldb_devtools_extension/   source of the DevTools extension (Flutter web)
```

## Development

```sh
# Package
cd packages/dart_sqldb
flutter pub get
flutter analyze

# Example app
cd packages/dart_sqldb/example
flutter run

# DevTools extension: rebuild after changing its source
cd packages/dart_sqldb_devtools_extension
dart run devtools_extensions build_and_copy --source=. --dest=../dart_sqldb/extension/devtools
dart run devtools_extensions validate --package=../dart_sqldb
```

Commit the rebuilt `packages/dart_sqldb/extension/devtools/build/`: users who install
from git receive the extension from that folder.

## Issues

Report problems at <https://github.com/AxeelPy/dart_sqlite/issues>.
