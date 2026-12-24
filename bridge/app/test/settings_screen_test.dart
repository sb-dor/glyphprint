import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glyphprint_bridge_app/autostart.dart';
import 'package:glyphprint_bridge_app/controller.dart';
import 'package:glyphprint_bridge_app/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows the settings and turns autostart on', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('screen');
    addTearDown(() => dir.deleteSync(recursive: true));
    final controller = BridgeController(File('${dir.path}/bridge.json'));
    await tester.runAsync(controller.start);
    addTearDown(controller.stop);
    final autostart = Autostart(
      os: 'linux',
      executable: '/opt/bridge',
      environment: {'HOME': dir.path},
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(controller: controller, autostart: autostart),
      ),
    );
    expect(find.text('192.168.1.50:9100'), findsOneWidget);
    expect(find.text(controller.config!.token), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(await tester.runAsync(autostart.isEnabled), isTrue);

    await tester.enterText(find.text('192.168.1.50:9100'), '10.0.0.7');
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 100; i++) {
      if (controller.config!.printers['front']!.host == '10.0.0.7') break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect('${controller.config!.printers['front']}', '10.0.0.7:9100');
  });
}
