import 'package:glyphprint/src/layout/slip_helpers.dart';
import 'package:test/test.dart';

void main() {
  group('wordWrap anti-widow', () {
    test('a lone last word pulls the previous line\'s last word down', () {
      expect(wordWrap('Manzil: Shahar, Namuna koʻchasi, 1', 32), [
        'Manzil: Shahar, Namuna',
        'koʻchasi, 1',
      ]);
    });

    test('does nothing when the previous line has fewer than 3 words', () {
      expect(wordWrap('aaaaaaaaaaaa bbbbbbbbbbbb c', 25), [
        'aaaaaaaaaaaa bbbbbbbbbbbb',
        'c',
      ]);
    });

    test('does nothing when the moved result would not fit', () {
      // Moving "ccccccc" would make "ccccccc d" (9) > width 8.
      expect(wordWrap('a b ccccccc d', 8), ['a b', 'ccccccc', 'd']);
    });

    test('leaves a last line of two or more words alone', () {
      expect(wordWrap('aa bb cc dd ee', 8), ['aa bb cc', 'dd ee']);
    });

    test('leaves a single-line text alone', () {
      expect(wordWrap('a b c', 10), ['a b c']);
    });
  });

  group('wrapHanging', () {
    test('continuation lines hang under the prefix by default', () {
      expect(wrapHanging('1. ', 'aaa bbb ccc', 9), [
        '1. aaa',
        '   bbb',
        '   ccc',
      ]);
    });

    test('an explicit indent replaces the prefix width', () {
      expect(wrapHanging('10. ', 'aaa bbb ccc', 10, indent: 3), [
        '10. aaa',
        '   bbb',
        '   ccc',
      ]);
    });
  });
}
