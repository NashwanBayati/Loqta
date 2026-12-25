import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/widgets/loqta_network_image.dart';

void main() {
  test('IQD price converted for filter buckets', () {
    expect(priceInUsd(75000, 'IQD'), 50);
    expect(priceInUsd(50, 'USD'), 50);
    expect(priceInUsd(0, 'USD'), isNull);
  });
  test('salary parsing Arabic digits', () {
    expect(parseSalaryIqdToUsd('٧٥٠٠٠'), 50);
    expect(parseSalaryIqdToUsd('حسب الاتفاق'), isNull);
  });
  test('Arabic search normalization', () {
    expect(matchesSearchQuery('بغداد جهاز', ['جهاز ضغط', 'Baghdad', 'بغداد']),
        isTrue);
    expect(matchesSearchQuery('إربيل', ['اربيل']), isTrue);
  });
}
