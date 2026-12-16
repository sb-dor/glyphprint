import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glyphprint_adapters_example/glyphprint_adapters_example.dart';

void main() {
  FlutterBluePlusTransport make(int maxChunkSize) => FlutterBluePlusTransport(
        remoteId: 'AA:BB',
        license: License.nonprofit,
        maxChunkSize: maxChunkSize,
      );

  test('maxChunkSize is validated when constructing', () {
    expect(() => make(19), throwsArgumentError);
    expect(() => make(513), throwsArgumentError);
    expect(make(20).maxChunkSize, 20);
    expect(make(512).maxChunkSize, 512);
  });
}
