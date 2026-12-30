import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import 'package:material_ui/material_ui.dart';
import 'package:nativeapi/nativeapi.dart'
    show Application, ApplicationSecondInstanceEvent;
import 'package:path_provider/path_provider.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'autostart.dart';
import 'controller.dart';
import 'settings_screen.dart';
import 'strings.dart';

const _id = 'io.github.sbdor.glyphprintBridge';

/// Kept for the life of the app: a collected tray icon disappears.
// ignore: unused_element
TrayIcon? _tray;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // A second copy would fight for the port and overwrite the settings; the
  // running one is told about it and shows its window.
  if (!Application.instance.requestSingleInstanceLock(_id, args)) exit(0);
  final directory = await getApplicationSupportDirectory();
  final controller = BridgeController(File('${directory.path}/bridge.json'));
  await controller.start();
  runApp(
    MaterialApp(
      title: 'Glyphprint Bridge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1E5AC8)),
      home: SettingsScreen(
        controller: controller,
        autostart: Autostart.forThisApp(),
      ),
    ),
  );
  await _setUpTray(controller, hidden: args.contains('--hidden'));
}

/// Closing the window leaves the bridge running behind the tray icon.
Future<void> _setUpTray(
  BridgeController controller, {
  required bool hidden,
}) async {
  final window = _mainWindow();
  if (window == null) return;
  Application.instance.addListener((event) {
    if (event is ApplicationSecondInstanceEvent &&
        !event.arguments.contains('--hidden')) {
      window.show();
      window.focus();
    }
  });
  // Without a tray the window must stay reachable, so closing it quits.
  // At sign-in the tray of a Linux desktop may come up after the app.
  if (Platform.isLinux && !await _hasLinuxTray(attempts: hidden ? 20 : 1)) {
    window.show();
    return;
  }
  final tray = _tray = TrayIcon.create();
  if (tray == null) {
    window.show();
    return;
  }
  window.title = 'Glyphprint Bridge';
  window.addListener((event) {
    if (event is WindowCloseRequestedEvent) {
      event.request.cancel();
      window.hide();
    }
  });

  void open() {
    window.show();
    window.focus();
  }

  Future<void> quit() async {
    await controller.stop();
    tray.dispose();
    exit(0);
  }

  final menu = Menu.create()!;
  for (final (label, action) in [
    (tr('Open', 'Открыть'), open),
    (tr('Quit', 'Выйти'), quit),
  ]) {
    final item = MenuItem.createWithLabelAndType(label, MenuItemType.normal)!;
    item.addListener((event) {
      if (event is MenuItemClickedEvent) action();
    });
    menu.addItem(item);
  }
  tray
    ..icon = ImageAsset.fromAsset('assets/tray.png')
    ..setTooltip('Glyphprint Bridge')
    ..setContextMenu(menu)
    ..setContextMenuTrigger(
      // macOS menu bar items open their menu on a plain click.
      Platform.isWindows
          ? ContextMenuTrigger.rightClicked
          : ContextMenuTrigger.clicked,
    )
    ..addListener((event) {
      if (Platform.isWindows && event is TrayIconClickedEvent) open();
    })
    ..setVisible(true);
}

Window? _mainWindow() {
  final manager = WindowManager.instance;
  if (Platform.isWindows) {
    // While the window is hidden "current" may be a helper window of the
    // system, so the runner's window is looked up by its class.
    final find = DynamicLibrary.open('user32.dll')
        .lookupFunction<
          Pointer<Void> Function(Pointer<Utf16>, Pointer<Utf16>),
          Pointer<Void> Function(Pointer<Utf16>, Pointer<Utf16>)
        >('FindWindowW');
    return using((arena) {
      final handle = find(
        'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16(allocator: arena),
        'Glyphprint Bridge'.toNativeUtf16(allocator: arena),
      );
      return handle == nullptr ? null : Window.createWithNativeWindow(handle);
    });
  }
  return manager.getCurrent() ?? manager.getAll().firstOrNull;
}

/// GNOME without an extension has no tray, and a tray icon there is silently
/// invisible.
Future<bool> _hasLinuxTray({required int attempts}) async {
  for (var i = 0; i < attempts; i++) {
    if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 500));
    try {
      final result = await Process.run('gdbus', [
        'call',
        '--session',
        '--dest=org.freedesktop.DBus',
        '--object-path=/org/freedesktop/DBus',
        '--method=org.freedesktop.DBus.NameHasOwner',
        'org.kde.StatusNotifierWatcher',
      ]);
      if ('${result.stdout}'.contains('true')) return true;
    } on ProcessException {
      return false;
    }
  }
  return false;
}
