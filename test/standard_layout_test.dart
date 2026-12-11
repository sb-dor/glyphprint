import 'package:glyphprint/src/layout/layout_helpers.dart';
import 'package:test/test.dart';

void main() {
  group('formatAmount', () {
    test('drops trailing zeros', () {
      expect(formatAmount(22), '22');
      expect(formatAmount(20.9), '20.9');
      expect(formatAmount(1.1), '1.1');
      expect(formatAmount(1.25), '1.25');
      expect(formatAmount(1.999), '2');
      expect(formatAmount(-1.5), '-1.5');
      expect(formatAmount(123456789), '123456789');
    });

    test('prints 0 for -0.0 and values that round to zero', () {
      expect(formatAmount(-0.0), '0');
      expect(formatAmount(0), '0');
      expect(formatAmount(-0.001), '0');
      expect(formatAmount(0.004), '0');
    });

    test('throws ArgumentError for non-finite input', () {
      expect(() => formatAmount(double.nan), throwsArgumentError);
      expect(() => formatAmount(double.infinity), throwsArgumentError);
      expect(() => formatAmount(double.negativeInfinity), throwsArgumentError);
    });
  });

  group('padEnd / padStart', () {
    test('padEnd left-aligns and truncates', () {
      expect(padEnd('ab', 4), 'ab  ');
      expect(padEnd('abcdef', 4), 'abcd');
    });

    test('padStart right-aligns and does not truncate', () {
      expect(padStart('ab', 4), '  ab');
      expect(padStart('abcdef', 4), 'abcdef');
    });
  });

  group('qtyRow', () {
    test('indents to the qty column on 80 mm', () {
      expect(
        qtyRow('ИТОГО К ОПЛАТЕ:', '22', 48),
        '${' ' * 20}ИТОГО К ОПЛАТЕ:${' ' * 11}22',
      );
    });

    test('shrinks the indent when the value is too wide for 58 mm', () {
      final row = qtyRow('ИТОГО К ОПЛАТЕ:', '123456789', 32);
      expect(row.length, 32);
      expect(row, '${' ' * 7}ИТОГО К ОПЛАТЕ: 123456789');
    });

    test('falls back to label, minGap spaces and value', () {
      final label = 'x' * 30;
      expect(qtyRow(label, '123', 32, minGap: 2), '$label  123');
    });
  });

  test('column widths for 80 mm and 58 mm', () {
    expect(
      [nameWidth(48), qtyWidth(48), priceWidth(48), totalWidth(48)],
      [20, 8, 8, 12],
    );
    expect(
      [nameWidth(32), qtyWidth(32), priceWidth(32), totalWidth(32)],
      [12, 6, 6, 8],
    );
  });

  test('formatDate is dd.MM.yy HH:mm', () {
    expect(formatDate(DateTime(2026, 4, 15, 15, 13)), '15.04.26 15:13');
    expect(formatDate(DateTime(2005, 1, 2, 3, 4)), '02.01.05 03:04');
  });
}
