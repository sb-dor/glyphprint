import 'dart:convert';

import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

import '../tool/preview.dart';

void main() {
  test('encodePbm writes a P4 header followed by the packed rows', () {
    final bitmap = Bitmap(10, 3);
    bitmap.set(0, 0);
    bitmap.set(9, 2);
    final pbm = encodePbm(bitmap);
    final header = ascii.encode('P4\n10 3\n');
    expect(pbm.sublist(0, header.length), header);
    expect(pbm.sublist(header.length), bitmap.toPacked());
    expect(pbm.length, header.length + 2 * 3);
  });
}
