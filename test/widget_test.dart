import 'package:aabhushan_tryon/data/catalog.dart';
import 'package:aabhushan_tryon/models/jewellery_item.dart';
import 'package:aabhushan_tryon/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

// Plain unit tests - they don't need a phone or a camera.
void main() {
  test('catalogue ids are unique', () {
    final ids = catalog.map((i) => i.id).toSet();
    expect(ids.length, catalog.length);
  });

  test('every category has at least one product', () {
    for (final type in JewelleryType.values) {
      expect(itemsOfType(type), isNotEmpty, reason: '$type has no items');
    }
  });

  test('all sprites live in assets/jewellery', () {
    for (final item in catalog) {
      expect(item.asset.startsWith('assets/jewellery/'), isTrue);
      expect(item.asset.endsWith('.png'), isTrue);
    }
  });

  test('anchors are inside the image', () {
    for (final item in catalog) {
      expect(item.anchorX, inInclusiveRange(0, 1), reason: item.id);
      expect(item.anchorY, inInclusiveRange(0, 1), reason: item.id);
    }
  });

  test('only hand pieces are catalogue-only', () {
    for (final item in catalog) {
      expect(item.type.canTryOn, item.type != JewelleryType.hand);
    }
  });

  test('Indian rupee formatting', () {
    expect(formatInr(999), '₹999');
    expect(formatInr(1499), '₹1,499');
    expect(formatInr(123456), '₹1,23,456');
  });
}
