import 'package:dart_sqldb_devtools_extension/main.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('BTreeViewer builds (dark: $dark)', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: themeFor(
          isDarkTheme: dark,
          ideTheme: IdeTheme(),
          theme: ThemeData(useMaterial3: true, colorScheme: dark ? darkColorScheme : lightColorScheme),
        ),
        home: const Scaffold(body: BTreeViewer()),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
