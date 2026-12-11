import 'package:flutter/material.dart';

import '../services/wishlist.dart';
import '../theme/app_theme.dart';

/// Tap-to-save heart. Rebuilds itself when the wishlist changes.
class HeartButton extends StatelessWidget {
  const HeartButton({super.key, required this.itemId, this.filled = false});

  final String itemId;

  /// true = sits on a camera / photo, so draw a frosted round background.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Wishlist.instance,
      builder: (context, child) {
        final saved = Wishlist.instance.contains(itemId);
        return IconButton(
          style: filled
              ? IconButton.styleFrom(backgroundColor: AppColors.frostButton)
              : null,
          tooltip: saved ? 'Remove from saved' : 'Save',
          onPressed: () => Wishlist.instance.toggle(itemId),
          icon: Icon(
            saved ? Icons.favorite : Icons.favorite_border,
            color: saved ? AppColors.heart : AppColors.inkSoft,
          ),
        );
      },
    );
  }
}
