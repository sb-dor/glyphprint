# glyphprint bridge

A browser cannot open a raw TCP socket, so `TcpTransport` throws
`unsupportedPlatform` on the web. Receipts still render in the browser; only the
last step is missing. The **bridge** does it: a small program on the computer
with the browser that takes the bytes over HTTP and sends them to the printer.

```
web app  --HTTP-->  bridge on 127.0.0.1:9180  --TCP 9100-->  printer
```

Both parts are in the [`bridge/`](https://github.com/sb-dor/glyphprint/tree/main/bridge)
folder of the repository. They are not published to pub.dev.

## 1. Run the bridge

On the computer where the browser runs, use either the desktop app or the
console program. Both serve the same bridge; run only one of them at a time,
since they use the same port. Each keeps its own settings file.

### Desktop app (macOS, Windows, Linux)

A window with the settings, an icon in the tray (the menu bar on macOS) and a
switch **Start when the computer turns on**.

Download it from the
[releases page](https://github.com/sb-dor/glyphprint/releases): take the newest
**Glyphprint Bridge** release and the file for your system. Unpack it, put the
whole folder (on macOS, the `.app`) where you keep programs, open it from there,
and only then turn on the start switch.

To build it yourself instead, use the Flutter SDK on the system it will run on:

```bash
git clone https://github.com/sb-dor/glyphprint.git
```

```bash
cd glyphprint/bridge/app && flutter build macos --release
```

Use `windows` or `linux` in place of `macos`. The result is in
`build/<system>/`.

1. Enter the printer's name, IP and port, and the address your web app is
   opened from. **Save**, then press the printer icon for a test slip.
2. Copy the token into the settings of your web app.
3. Turn on **Start when the computer turns on**. The app then starts in the
   tray after you sign in. If the till must print without anyone signing in by
   hand, turn on automatic sign-in in the system settings.

Closing the window leaves the bridge running; quit it from the tray icon. A
Linux desktop without a tray (GNOME without the AppIndicator extension) shows
no icon, so there closing the window quits. The builds are not signed, so macOS
and Windows warn on the first start.

### Console program

On the computer where the browser runs (it needs the Dart SDK):

```bash
git clone https://github.com/sb-dor/glyphprint.git
```

```bash
cd glyphprint/bridge/server && dart pub get
```

```bash
dart run bin/bridge.dart
```

The first run writes `bridge.json` with default values and new random secrets,
and opens the **settings page** in the browser. Set there:

| Field | Default | What to enter |
|---|---|---|
| Printers | `front`, `192.168.1.50`, `9100` | The name your app prints to, and the printer's IP and port. Add as many as you need |
| Web app addresses | `http://localhost:8080` | Where your web app is opened from: scheme, host and port, no path. Every other website is refused |
| Token | generated | Copy it into the settings of your web app |
| Bridge port | `9180` | Change only if it is taken; used after a restart |

**Test** prints a short slip, so you can check the address before using the
till. Changes apply when you press **Save**. The web app can print only to the
printers listed here.

Later, open the page again with the link the bridge prints when started in a
terminal, or run:

```bash
dart run bin/bridge.dart --settings
```

The link ends in a secret key that is separate from the print token, so a web
app that can print cannot change the settings. You can also edit `bridge.json`
by hand and restart.

To ship it without the SDK, compile one executable on the target system:

```bash
dart compile exe bin/bridge.dart -o bridge
```

Then start it with your system's autostart.

## 2. Print from the web app

```yaml
dependencies:
  glyphprint: ^0.2.0
  glyphprint_bridge_client:
    git:
      url: https://github.com/sb-dor/glyphprint.git
      path: bridge/client
```

```dart
import 'package:glyphprint/glyphprint.dart';
import 'package:glyphprint_bridge_client/glyphprint_bridge_client.dart';

Future<void> printFromWeb(Receipt receipt, String token) async {
  final printer = GlyphPrinter(paper: PaperWidth.mm80);
  await printer.print(
    receipt,
    via: BridgeTransport(printer: 'front', token: token),
  );
}
```

Failures arrive as the usual `PrinterTransportException`:

| `failure` | Meaning |
|---|---|
| `connectionFailed` | The bridge is not running, the browser blocked the request, or the printer is unreachable |
| `permissionDenied` | Wrong token, or the page's address is not in `origins` |
| `notFound` | No printer with this name in `bridge.json` |
| `sendFailed` | The job was not confirmed. It may still have printed, so ask before repeating |

Jobs for one printer print one after another. A job that waited more than 15
seconds behind a stalled printer is dropped and reported as `sendFailed`, so it
does not come out later next to the cashier's retry.

## Browsers

- **Chrome and Edge:** a page served over HTTPS may call `127.0.0.1`. Chrome
  asks the user once to allow access to the local network; it must be allowed.
- **Firefox:** `127.0.0.1` is expected to work from an HTTPS page. We have not
  tested it.
- **Safari (macOS and iOS):** blocks an HTTPS page from calling
  `http://127.0.0.1` ([WebKit bug](https://bugs.webkit.org/show_bug.cgi?id=171934)),
  so the bridge does not work there.

## Security

- The bridge listens on `127.0.0.1` only. Other devices on the network cannot
  reach it.
- A request needs the token, and a browser request must come from an address in
  `origins`.
- The settings page needs its own key from the link. Keep that link to yourself.
- The token is visible to whoever can use your web app in that browser. Give it
  to the app as a setting typed in on the till, not as a constant in code that
  anyone can download.

## Limits

Printing from a phone or tablet through a bridge on another computer is not
supported: that needs HTTPS on the bridge. A printer connected by USB can be
reached from Chrome with WebUSB or Web Serial without any bridge; glyphprint has
no transport for those yet.
