import 'dart:io';

import 'package:flutter/services.dart';
import 'package:glyphprint_bridge/glyphprint_bridge.dart';
import 'package:material_ui/material_ui.dart';

import 'autostart.dart';
import 'controller.dart';
import 'strings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    required this.autostart,
  });

  final BridgeController controller;
  final Autostart autostart;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

typedef _Printer = ({
  TextEditingController name,
  TextEditingController address,
});

class _SettingsScreenState extends State<SettingsScreen> {
  final _port = TextEditingController();
  final _token = TextEditingController();
  final _origins = TextEditingController();
  final List<_Printer> _printers = [];
  BridgeConfig? _shown;
  bool _autostart = false;

  BridgeController get _bridge => widget.controller;

  @override
  void initState() {
    super.initState();
    _bridge.addListener(_changed);
    _fill();
    _readAutostart();
  }

  @override
  void dispose() {
    _bridge.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {
    // Keeps what is being typed unless the settings themselves changed.
    if (!identical(_bridge.config, _shown)) _fill();
  });

  void _fill() {
    final config = _shown = _bridge.config;
    if (config == null) return;
    _port.text = '${config.port}';
    _token.text = config.token;
    _origins.text = config.origins.join('\n');
    _printers
      ..clear()
      ..addAll([
        for (final entry in config.printers.entries)
          _printer(entry.key, '${entry.value}'),
      ]);
  }

  _Printer _printer(String name, String address) => (
    name: TextEditingController(text: name),
    address: TextEditingController(text: address),
  );

  Future<void> _readAutostart() async {
    final enabled = await widget.autostart.isEnabled();
    if (mounted) setState(() => _autostart = enabled);
  }

  Future<void> _setAutostart(bool value) async {
    try {
      value
          ? await widget.autostart.enable()
          : await widget.autostart.disable();
    } on IOException catch (e) {
      _say('$e');
    }
    await _readAutostart();
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    final names = [for (final p in _printers) p.name.text.trim()];
    if (names.toSet().length != names.length) {
      return _say(
        tr('Printer names must differ', 'Имена принтеров не должны совпадать'),
      );
    }
    try {
      await _bridge.save(
        port: int.tryParse(_port.text.trim()) ?? 0,
        token: _token.text.trim(),
        origins: [
          for (final line in _origins.text.split('\n'))
            if (line.trim().isNotEmpty) line.trim(),
        ],
        printers: {
          for (final p in _printers) p.name.text.trim(): p.address.text.trim(),
        },
      );
      _say(tr('Saved', 'Сохранено'));
    } on FormatException catch (e) {
      _say(e.message);
    } on SocketException catch (e) {
      _say(tr('The port is busy: ', 'Порт занят: ') + e.message);
    } on FileSystemException catch (e) {
      _say(e.message);
    }
  }

  Future<void> _test(String name) async {
    try {
      await _bridge.testPrint(name);
      _say(tr('Sent to the printer', 'Отправлено на принтер'));
    } catch (e) {
      _say('${tr('Not printed', 'Не напечатано')}: $e');
    }
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    _say(tr('Copied', 'Скопировано'));
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  @override
  Widget build(BuildContext context) {
    final running = _bridge.running;
    final config = _bridge.config;
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              running ? Icons.check_circle : Icons.error,
              color: running ? Colors.green : Colors.red,
            ),
            title: Text(
              running
                  ? tr('Bridge is running', 'Мост работает')
                  : tr('Bridge is not running', 'Мост не работает'),
            ),
            subtitle: Text(_bridge.error ?? 'http://127.0.0.1:${config?.port}'),
            trailing: running
                ? null
                : OutlinedButton(
                    onPressed: _bridge.start,
                    child: Text(tr('Retry', 'Повторить')),
                  ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              tr(
                'Start when the computer turns on',
                'Запускать при включении компьютера',
              ),
            ),
            subtitle: Text(
              tr(
                'Starts in the tray after you sign in',
                'Запускается в трее после входа в систему',
              ),
            ),
            value: _autostart,
            onChanged: _setAutostart,
          ),
          if (config != null) ...[
            _title(tr('Printers', 'Принтеры')),
            for (final (i, p) in _printers.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: p.name,
                        decoration: InputDecoration(
                          labelText: tr('Name', 'Имя'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: p.address,
                        decoration: const InputDecoration(labelText: 'IP:port'),
                      ),
                    ),
                    IconButton(
                      tooltip: tr(
                        'Test print (saved settings)',
                        'Тестовая печать (по сохранённым настройкам)',
                      ),
                      onPressed: running
                          ? () => _test(p.name.text.trim())
                          : null,
                      icon: const Icon(Icons.print),
                    ),
                    IconButton(
                      tooltip: tr('Remove', 'Удалить'),
                      onPressed: () => setState(() => _printers.removeAt(i)),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _printers.add(_printer('', ''))),
                icon: const Icon(Icons.add),
                label: Text(tr('Add printer', 'Добавить принтер')),
              ),
            ),
            _title(tr('Web app', 'Веб-приложение')),
            TextField(
              controller: _origins,
              minLines: 1,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: tr(
                  'Site addresses, one per line',
                  'Адреса сайтов, по одному в строке',
                ),
                hintText: 'https://kassa.example.com',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _token,
              decoration: InputDecoration(
                labelText: tr('Token', 'Токен'),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: tr('Copy', 'Копировать'),
                      onPressed: () => _copy(_token.text),
                      icon: const Icon(Icons.copy),
                    ),
                    IconButton(
                      tooltip: tr('New token', 'Новый токен'),
                      onPressed: () => _token.text = generateToken(),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _port,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('Port', 'Порт')),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _save,
              child: Text(tr('Save', 'Сохранить')),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(tr('Log', 'Журнал')),
              children: [
                SelectableText(
                  _bridge.log.join('\n'),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
