import 'package:test/test.dart';

import '../example/glyphprint_example.dart';

void main() {
  test('example receipt renders to ESC/POS bytes starting with init', () {
    final bytes = buildExampleReceiptBytes();
    expect(bytes, isNotEmpty);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
  });

  test('Kazakh and Uzbek examples render too', () {
    for (final lang in ['kk', 'uz']) {
      final bytes = buildExampleReceiptBytes(language: lang);
      expect(bytes.sublist(0, 2), [0x1B, 0x40], reason: lang);
    }
  });
}
