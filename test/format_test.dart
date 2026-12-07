import 'package:flutter_test/flutter_test.dart';
import 'package:stature_sum/utils/format.dart';

void main() {
  test('formatMoney groups thousands and keeps two decimals', () {
    expect(formatMoney(0), 'R\u00A00.00');
    expect(formatMoney(999.5), 'R\u00A0999.50');
    expect(formatMoney(1250000), 'R\u00A01\u00A0250\u00A0000.00');
  });

  test('formatMoney handles negatives and signs', () {
    expect(formatMoney(-1234.5), '-R\u00A01\u00A0234.50');
    expect(formatMoney(-0.001), 'R\u00A00.00');
    expect(formatMoney(50, signed: true), '+R\u00A050.00');
  });

  test('csvEscape quotes values that need it', () {
    expect(csvEscape('plain'), 'plain');
    expect(csvEscape('a,b'), '"a,b"');
    expect(csvEscape('say "hi"'), '"say ""hi"""');
  });
}
