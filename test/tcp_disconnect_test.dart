@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

void main() {
  test(
    'disconnect drops the socket if the printer keeps its side open',
    () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      Socket? printer;
      var received = 0;
      var reset = false;
      server.listen((socket) {
        printer = socket;
        socket.done.then(
          (_) {},
          onError: (Object _) {
            reset = true;
          },
        );
        socket.listen(
          (data) => received += data.length,
          onError: (Object _) {
            reset = true;
          },
        );
      });
      final transport = TcpTransport(host: '127.0.0.1', port: server.port);
      await transport.send(Uint8List(1000));
      await transport.disconnect();
      expect(received, 1000);

      // A dropped socket answers further writes with a reset.
      for (var i = 0; i < 20 && !reset; i++) {
        printer!.add([1]);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(reset, isTrue);
      printer!.destroy();
      await server.close();
    },
  );
}
