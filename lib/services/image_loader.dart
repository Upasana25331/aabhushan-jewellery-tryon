import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// Loads jewellery PNGs from the asset bundle as [ui.Image] (what a Canvas
/// needs) and keeps them in memory so switching items is instant.
class ImageLoader {
  static final Map<String, ui.Image> _cache = {};

  static Future<ui.Image> load(String assetPath) async {
    final cached = _cache[assetPath];
    if (cached != null) return cached;
    final data = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return _cache[assetPath] = frame.image;
  }
}
