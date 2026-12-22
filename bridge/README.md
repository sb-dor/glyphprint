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

On the computer where the browser runs (it needs the Dart SDK):

```bash
git clone https://github.com/sb-dor/glyphprint.git
```

```bash
cd glyphprint/bridge/server && dart pub get
```

```bash
dart run bin/bridge.dart --init
```

`--init` writes `bridge.json` with a random token. Edit it:

```json
{
  "port": 9180,
  "token": "generated for you, keep it",
  "origins": ["https://pos.example.com"],
  "printers": {
    "front": "192.168.1.50:9100",
    "kitchen": "192.168.1.51"
  }
}
```

- `origins`: the addresses your web app is opened from (scheme, host and port,
  no path). Every other website is refused.
- `printers`: the names your app uses. The web app cannot send to any other
  address. The port is 9100 if you leave it out.

```bash
dart run bin/bridge.dart
```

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
- The token is visible to whoever can use your web app in that browser. Give it
  to the app as a setting typed in on the till, not as a constant in code that
  anyone can download.

## Limits

Printing from a phone or tablet through a bridge on another computer is not
supported: that needs HTTPS on the bridge. A printer connected by USB can be
reached from Chrome with WebUSB or Web Serial without any bridge; glyphprint has
no transport for those yet.
