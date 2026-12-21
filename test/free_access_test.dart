import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/access/free_access.dart';

void main() {
  group('region from locale', () {
    test('reads the region in its usual spellings', () {
      expect(regionOf('ml_IN'), 'IN');
      expect(regionOf('en-in'), 'IN');
      expect(regionOf('ar_AE.UTF-8'), 'AE');
      expect(regionOf('zh_Hant_TW'), 'TW');
    });

    test('is null when the locale names no region', () {
      expect(regionOf('en'), isNull);
      expect(regionOf(''), isNull);
    });
  });

  group('free access', () {
    test('is automatic in low and lower-middle income economies', () {
      expect(freeAccessFor(region: 'IN', declared: false), FreeAccessReason.region);
      expect(freeAccessFor(region: 'YE', declared: false), FreeAccessReason.region);
    });

    test('anyone who says they cannot afford it gets it', () {
      expect(freeAccessFor(region: 'AE', declared: true), FreeAccessReason.declared);
      expect(freeAccessFor(region: null, declared: true), FreeAccessReason.declared);
    });

    test('otherwise the fee applies', () {
      expect(freeAccessFor(region: 'AE', declared: false), FreeAccessReason.none);
      expect(freeAccessFor(region: null, declared: false), FreeAccessReason.none);
    });
  });
}
