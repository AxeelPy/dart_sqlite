# dart_sqldb_devtools_extension

Source of the DevTools extension shipped with `package:dart_sqldb`. It shows the
contents of the in-memory `BTree` in a table, using the `ext.dart_sqldb.getBTree`
service extension that `DB.init()` registers in debug mode.

The compiled extension lives in `../dart_sqldb/extension/devtools/`.

## Develop

Run in the simulated DevTools environment (or use the
"devtools extension (simulated environment)" launch configuration):

```sh
flutter run -d chrome --dart-define=use_simulated_environment=true
```

Paste the VM service URI of a running debug app that uses `dart_sqldb` to connect.

Use `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`:
`devtools_extensions` builds its app shell with `material_ui`, and widgets from the
other library find no Material ancestor.

## Build

```sh
dart run devtools_extensions build_and_copy --source=. --dest=../dart_sqldb/extension/devtools
dart run devtools_extensions validate --package=../dart_sqldb
```
