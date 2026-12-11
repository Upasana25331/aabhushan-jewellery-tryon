/// The kinds of jewellery in the catalogue.
/// `hand` pieces (rings, bangles) are shown in the catalogue only - face
/// tracking cannot place them, that needs hand tracking (future scope).
enum JewelleryType { earring, necklace, tikka, hand }

extension JewelleryTypeInfo on JewelleryType {
  String get label => switch (this) {
        JewelleryType.earring => 'Earrings',
        JewelleryType.necklace => 'Necklaces',
        JewelleryType.tikka => 'Maang Tikka',
        JewelleryType.hand => 'Rings & Bracelets',
      };

  bool get canTryOn => this != JewelleryType.hand;
}

/// One product in the catalogue.
///
/// Every sprite (PNG) has an **anchor**: the spot on the image (as a fraction of
/// its width / height) that is pinned to the body - the middle of a stud, the
/// top of a chain, and so on. [sizeFactor] and [yOffset] are relative to the
/// detected face, so one entry works for any face size.
class JewelleryItem {
  const JewelleryItem({
    required this.id,
    required this.name,
    required this.type,
    required this.asset,
    required this.priceInr,
    required this.sizeFactor,
    this.description = '',
    this.yOffset = 0,
    this.anchorX = 0.5,
    this.anchorY = 0.0,
    this.mirrorSecond = false,
  });

  final String id;
  final String name;
  final JewelleryType type;
  final String asset;
  final int priceInr;
  final String description;

  /// Earring / tikka: sprite height as a fraction of the face HEIGHT.
  /// Necklace: sprite width as a fraction of the face WIDTH.
  final double sizeFactor;

  /// Extra vertical shift, as a fraction of face height (positive = down).
  /// Earring: below the ear landmark (the lobe). Necklace: below the chin.
  /// Tikka: from the top of the face box.
  final double yOffset;

  /// Pinned point inside the image (0..1 of its width / height).
  final double anchorX;
  final double anchorY;

  /// Earrings: flip the image for the second ear (for asymmetric designs).
  final bool mirrorSecond;
}
