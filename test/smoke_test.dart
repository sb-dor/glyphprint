@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('pubspec names the package and declares no runtime dependencies', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('name: glyphprint'));
    expect(
      RegExp(r'^dependencies:', multiLine: true).hasMatch(pubspec),
      isFalse,
      reason: 'glyphprint must have zero runtime dependencies',
    );
  });
}
