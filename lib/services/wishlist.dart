import 'package:flutter/foundation.dart';

/// The "saved" hearts. Lives in memory only (cleared when the app closes) -
/// persisting it with shared_preferences is a nice extension.
class Wishlist extends ChangeNotifier {
  Wishlist._();
  static final Wishlist instance = Wishlist._();

  final Set<String> _ids = {};

  bool contains(String id) => _ids.contains(id);

  void toggle(String id) {
    if (!_ids.remove(id)) _ids.add(id);
    notifyListeners();
  }
}
